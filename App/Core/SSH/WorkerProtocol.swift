import Foundation

struct WorkerScope: Codable, Equatable, Sendable {
    let profile: UUID
    let owner: UUID
    var path: String { profile.uuidString + "/" + owner.uuidString }
}

struct WorkerJob: Codable, Identifiable, Sendable {
    var id = UUID()
    let scope: WorkerScope
    let destination: String
    let model: String
    let instructions: String
    let prompt: String
    let runs: Int
    var page: String? = nil
    var continuous: Bool? = nil
    var carry: Bool? = nil
    var intervalMinutes: Int? = nil
    static let intervals = [15, 30, 60, 360, 1440]

    var valid: Bool {
        Self.intervals.contains(intervalMinutes ?? 60) && (1...24).contains(runs) && (1...256).contains(model.utf8.count) &&
        (1...512).contains(destination.utf8.count) && !prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        prompt.utf8.count + instructions.utf8.count <= 2048
    }
}

struct WorkerEvent: Codable, Identifiable, Sendable {
    let id: UUID
    let run: Int
    let date: Date
    let phase: Phase
    let result: String?
    enum Phase: String, Codable, Sendable { case running, completed, failed, interrupted }
}

struct WorkerStatus: Codable, Identifiable, Sendable {
    let id: UUID
    let runs: Int
    let continuous: Bool
    let title: String
    let stopped: Bool
    let last: WorkerEvent?
    var paused: Bool?
    var intervalMinutes: Int?
}

struct WorkerReport: Codable, Sendable {
    let version: Int
    let scope: WorkerScope
    let destination: String
    let model: String
    let pages: [String]
    let checked: Date?
    let jobs: [WorkerStatus]
    var deploymentControls: Bool?
}

enum WorkerCommand: Codable, Sendable {
    case list(WorkerScope)
    case submit(WorkerJob)
    case stop(WorkerScope, UUID)
    case pause(WorkerScope, UUID, Bool)
    case events(WorkerScope, UUID, Int)

    func shell() throws -> String {
        let bytes = try JSONEncoder().encode(self)
        let command = "\"$HOME/.tact-worker/tact-worker\" request " + bytes.base64EncodedString()
        guard command.utf8.count <= 4096 else { throw CocoaError(.fileWriteOutOfSpace) }
        return command
    }
}
