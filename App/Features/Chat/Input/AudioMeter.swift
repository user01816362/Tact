import AVFoundation

// AVFoundation updates this channel during capture. Only the polling task reads power.
private struct PowerSource: @unchecked Sendable {
    let channel: AVCaptureAudioChannel
}

enum AudioMeter {
    static func normalized(_ power: Float) -> Double {
        min(1, max(0, (Double(power) + 55) / 50))
    }

    static func monitor(_ session: AVCaptureSession, update: @escaping @MainActor @Sendable (Double) -> Void) -> Task<Void, Never>? {
        guard let channel = session.outputs.compactMap({ $0.connection(with: .audio) }).first?.audioChannels.first else {
            return nil
        }
        let source = PowerSource(channel: channel)
        return Task {
            while !Task.isCancelled {
                await update(normalized(source.channel.averagePowerLevel))
                do { try await Task.sleep(for: .milliseconds(80)) } catch { return }
            }
        }
    }
}
