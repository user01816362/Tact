import Foundation

enum WorkflowReport {
    enum Query {
        case workflows
        case runs
        case jobs(Int)
        case annotations(Int)
        case artifacts(Int)

        var path: String {
            switch self {
            case .workflows: "actions/workflows"
            case .runs: "actions/runs"
            case .jobs(let id): "actions/runs/\(id)/jobs"
            case .annotations(let id): "check-runs/\(id)/annotations"
            case .artifacts(let id): "actions/runs/\(id)/artifacts"
            }
        }
    }

    struct Workflows: Decodable { let workflows: [Workflow] }
    struct Workflow: Decodable, Identifiable {
        let id: Int
        let path: String
        let state: String
    }

    struct Runs: Decodable { let workflow_runs: [Run] }
    struct Run: Decodable, Identifiable {
        let id: Int
        let display_title: String?
        let name: String?
        let run_number: Int
        let head_sha: String
        let conclusion: String?
        let status: String
    }

    struct Jobs: Decodable { let jobs: [Job] }
    struct Job: Decodable, Identifiable {
        let id: Int
        let name: String
        let status: String
        let conclusion: String?
        let head_sha: String
        let check_run_url: String?
        let steps: [Step]?

        struct Step: Decodable {
            let name: String
            let conclusion: String?
        }

        var check: Int? {
            guard let check_run_url, let last = check_run_url.split(separator: "/").last else { return nil }
            return Int(last)
        }

        var summary: String {
            let failed = steps?.first { $0.conclusion == "failure" }?.name
            return [name, conclusion ?? status, failed, String(head_sha.prefix(12))].compactMap { $0 }.joined(separator: " · ")
        }
    }

    struct Annotation: Decodable {
        let path: String
        let start_line: Int
        let annotation_level: String
        let message: String
        var summary: String { "\(path):\(start_line) · \(annotation_level) · \(message.prefix(800))" }
    }

    struct Artifacts: Decodable { let artifacts: [Artifact] }
    struct Artifact: Decodable, Identifiable {
        let id: Int
        let name: String
        let size_in_bytes: Int64
        let expired: Bool
        let digest: String?
    }
}

extension GitHubRepository {
    func dispatchRequest(_ id: Int, ref: String) throws -> URLRequest {
        guard dispatchEnabled, id > 0, !ref.isEmpty, ref.utf8.count < 256,
              ref.rangeOfCharacter(from: .whitespacesAndNewlines) == nil,
              ref.rangeOfCharacter(from: .controlCharacters) == nil else { throw Provider.Failure.configuration }
        var request = repositoryRequest("actions/workflows/\(id)/dispatches", listing: false)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(["ref": ref])
        return request
    }

    func startWorkflow(_ id: Int, ref: String) async throws -> Int {
        let request = try dispatchRequest(id, ref: ref)
        return try await NetworkClient.createdNumber(request, status: 200, key: "workflow_run_id")
    }

    func report<T: Decodable & Sendable>(_ query: WorkflowReport.Query, as: T.Type) async throws -> T {
        let data = try await fetch(repositoryRequest(query.path, listing: true))
        return try JSONDecoder().decode(T.self, from: data)
    }

    func workflowRun(_ id: Int) async throws -> WorkflowReport.Run {
        guard id > 0 else { throw Provider.Failure.configuration }
        let bytes = try await fetch(repositoryRequest("actions/runs/\(id)", listing: false))
        let run = try JSONDecoder().decode(WorkflowReport.Run.self, from: bytes)
        guard run.id == id else { throw Provider.Failure.incomplete }
        return run
    }

    func diagnostics(run: Int) async throws -> String {
        guard run > 0 else { throw Provider.Failure.configuration }
        let result = try await report(.jobs(run), as: WorkflowReport.Jobs.self)
        var lines = result.jobs.prefix(20).map(\.summary)
        let failures = result.jobs.filter { $0.conclusion == "failure" }.prefix(3)
        for job in failures {
            guard let check = job.check else { continue }
            try Task.checkCancellation()
            let annotations = try await report(.annotations(check), as: [WorkflowReport.Annotation].self)
            lines += annotations.prefix(5).map(\.summary)
        }
        return String(lines.joined(separator: "\n").prefix(16000))
    }
}
