import AVFoundation
import CoreML
import Foundation

enum LocalSpeechModel {
    static func location(_ root: URL, _ id: UUID) -> URL {
        root.appending(path: "SpeechModels").appending(path: id.uuidString + ".mlmodelc")
    }

    @concurrent static func install(_ source: URL, root: URL) async throws -> Transcription {
        guard source.startAccessingSecurityScopedResource() else { throw CocoaError(.fileReadNoPermission) }
        defer { source.stopAccessingSecurityScopedResource() }
        guard source.pathExtension.lowercased() == "mlmodel",
              let size = try source.resourceValues(forKeys: [.fileSizeKey]).fileSize,
              (1...536870912).contains(size) else { throw Provider.Failure.configuration }
        let compiled = try await MLModel.compileModel(at: source)
        let manager = FileManager.default
        defer { try? manager.removeItem(at: compiled) }
        _ = try load(compiled)
        try Task.checkCancellation()
        let id = UUID()
        let destination = location(root, id)
        try manager.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
        try manager.moveItem(at: compiled, to: destination)
        return Transcription(endpoint: "local:coreml", model: source.deletingPathExtension().lastPathComponent, serviceID: id)
    }

    private static func load(_ url: URL) throws -> (MLModel, Int, [String]) {
        let model = try MLModel(contentsOf: url, configuration: MLModelConfiguration())
        let description = model.modelDescription
        guard description.inputDescriptionsByName.count == 1,
              let audio = description.inputDescriptionsByName["audio"]?.multiArrayConstraint,
              audio.dataType == .float32, audio.shape.count == 2, audio.shape[0].intValue == 1,
              (16000...480000).contains(audio.shape[1].intValue),
              let metadata = description.metadata[.creatorDefinedKey] as? [String: String],
              let json = metadata["ctc_vocabulary"], json.utf8.count <= 1048576,
              let vocabulary = try? JSONDecoder().decode([String].self, from: Data(json.utf8)),
              vocabulary.count >= 2, vocabulary.first == "", vocabulary.allSatisfy({ $0.utf8.count <= 64 })
        else { throw Provider.Failure.configuration }
        if let tokens = description.outputDescriptionsByName["tokens"]?.multiArrayConstraint {
            guard tokens.dataType == .int32, tokens.shape.count == 2, tokens.shape[0].intValue == 1,
                  (1...8192).contains(tokens.shape[1].intValue) else { throw Provider.Failure.configuration }
        } else {
            guard let logits = description.outputDescriptionsByName["logits"]?.multiArrayConstraint,
                  logits.dataType == .float32, logits.shape.count == 3, logits.shape[0].intValue == 1,
                  (1...8192).contains(logits.shape[1].intValue), logits.shape[2].intValue == vocabulary.count,
                  logits.shape[1].intValue * vocabulary.count <= 2_000_000 else { throw Provider.Failure.configuration }
        }
        return (model, audio.shape[1].intValue, vocabulary)
    }

    @concurrent static func recognize(_ data: Data, modelURL: URL) async throws -> String {
        let file = URL.temporaryDirectory.appending(path: UUID().uuidString + ".m4a")
        try data.write(to: file, options: [.atomic, .completeFileProtection])
        defer { try? FileManager.default.removeItem(at: file) }
        let recording = try AVAudioFile(forReading: file, commonFormat: .pcmFormatFloat32, interleaved: false)
        let format = recording.processingFormat
        guard format.sampleRate == 16000, format.channelCount == 1 else { throw Provider.Failure.configuration }
        let (model, count, vocabulary) = try load(modelURL)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count))
        else { throw Provider.Failure.incomplete }
        var decoder = CTCDecoder(vocabulary: vocabulary)
        while recording.framePosition < recording.length {
            try Task.checkCancellation()
            try recording.read(into: buffer)
            guard buffer.frameLength > 0, let samples = buffer.floatChannelData?[0] else { break }
            let audio = try MLMultiArray(shape: [1, NSNumber(value: count)], dataType: .float32)
            let values = audio.dataPointer.assumingMemoryBound(to: Float.self)
            for i in 0..<count { values[i] = i < Int(buffer.frameLength) ? samples[i] : 0 }
            let input = try MLDictionaryFeatureProvider(dictionary: ["audio": MLFeatureValue(multiArray: audio)])
            let output = try await model.prediction(from: input)
            if let tokens = output.featureValue(for: "tokens")?.multiArrayValue, tokens.count <= 8192 {
                for i in 0..<tokens.count { try decoder.append(tokens[i].intValue) }
            } else if let scores = output.featureValue(for: "logits")?.multiArrayValue,
                      scores.count <= 2_000_000, scores.count % vocabulary.count == 0,
                      scores.shape.last?.intValue == vocabulary.count {
                for offset in stride(from: 0, to: scores.count, by: vocabulary.count) {
                    try Task.checkCancellation()
                    try decoder.appendScores { scores[offset + $0].floatValue }
                }
            } else { throw Provider.Failure.incomplete }
        }
        let result = decoder.text
        guard !result.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw Provider.Failure.incomplete }
        return result
    }
}
