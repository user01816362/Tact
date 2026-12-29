import AVFoundation
import Foundation

@MainActor
enum RemoteRecording {
    static func record(ready: () -> Bool, meter: (Double) -> Void) async throws -> Data {
        guard await AVCaptureDevice.requestAccess(for: .audio) else { throw LiveDictation.Failure.permission }
        try Task.checkCancellation()
        let session = AVAudioSession.sharedInstance()
        let category = session.category
        let mode = session.mode
        let options = session.categoryOptions
        try session.setCategory(.record, mode: .default)
        defer {
            try? session.setActive(false, options: .notifyOthersOnDeactivation)
            try? session.setCategory(category, mode: mode, options: options)
        }
        try session.setActive(true)
        let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString + ".m4a")
        defer { try? FileManager.default.removeItem(at: url) }
        let recorder = try AVAudioRecorder(url: url, settings: [
            AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 16_000,
            AVNumberOfChannelsKey: 1, AVEncoderBitRateKey: 48_000
        ])
        recorder.isMeteringEnabled = true
        guard recorder.prepareToRecord() else { throw LiveDictation.Failure.unavailable }
        try FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: url.path)
        guard recorder.record(forDuration: 180) else { throw LiveDictation.Failure.unavailable }
        defer { recorder.stop() }
        while !ready() {
            try Task.checkCancellation()
            if !recorder.isRecording { break }
            recorder.updateMeters()
            meter(AudioMeter.normalized(recorder.averagePower(forChannel: 0)))
            try await Task.sleep(for: .milliseconds(80))
        }
        try Task.checkCancellation()
        recorder.stop()
        return try Data(contentsOf: url)
    }
}
