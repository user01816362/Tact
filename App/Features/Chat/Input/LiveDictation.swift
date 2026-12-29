import AVFoundation
import Foundation
import Speech

enum LiveDictation {
    enum Failure: LocalizedError {
        case permission, unavailable

        var errorDescription: String? {
            switch self {
            case .permission: String(localized: "Allow microphone access in Settings to dictate.")
            case .unavailable: String(localized: "Dictation is unavailable for this device or language.")
            }
        }
    }

    @concurrent static func listen(locale: Locale, meter: @escaping @MainActor @Sendable (Double) -> Void,
                                   update: @escaping @MainActor @Sendable (String) -> Void) async throws {
        guard await AVCaptureDevice.requestAccess(for: .audio) else { throw Failure.permission }
        guard let supported = await DictationTranscriber.supportedLocale(equivalentTo: locale),
              let microphone = AVCaptureDevice.default(.microphone, for: .audio, position: .unspecified)
        else { throw Failure.unavailable }
        try Task.checkCancellation()
        let transcriber = DictationTranscriber(locale: supported, preset: .progressiveLongDictation)
        if let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
            try await request.downloadAndInstall()
        }
        try Task.checkCancellation()
        let provider = try await CaptureInputSequenceProvider.providerWithSession(from: microphone, compatibleWith: [transcriber])
        let inputs = provider.analyzerInputs
        let analyzer = SpeechAnalyzer(modules: [transcriber])
        try Task.checkCancellation()
        start(provider.captureSession)
        let monitor = AudioMeter.monitor(provider.captureSession, update: meter)
        defer {
            monitor?.cancel()
            stop(provider.captureSession)
        }
        await update("")
        try await withThrowingDiscardingTaskGroup { group in
            group.addTask {
                do {
                    if let end = try await analyzer.analyzeSequence(inputs) {
                        try await analyzer.finalizeAndFinish(through: end)
                    } else {
                        await analyzer.cancelAndFinishNow()
                    }
                } catch {
                    await analyzer.cancelAndFinishNow()
                    throw error
                }
            }
            group.addTask {
                // Allow the final revision to replace the live hypothesis on Stop.
                try await withTaskCancellationShield {
                    var transcript = AttributedString()
                    for try await result in transcriber.results {
                        if let range = transcript.rangeOfAudioTimeRangeAttributes(intersecting: result.range) {
                            transcript.replaceSubrange(range, with: result.text)
                        } else {
                            transcript.append(result.text)
                        }
                        await update(String(transcript.characters))
                    }
                }
            }
        }
    }

    // Session startup and shutdown block, so both stay on the capture task's background executor.
    private static func start(_ session: AVCaptureSession) { session.startRunning() }
    private static func stop(_ session: AVCaptureSession) { session.stopRunning() }
}
