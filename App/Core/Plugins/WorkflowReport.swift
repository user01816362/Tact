import Foundation

enum WorkflowReport {
    enum Query {
        case runs
        case jobs(Int)
        case annotations(Int)
        case artifacts(Int)

        var path: String {
            switch self {
            case .runs: "actions/runs"
            case .jobs(let id): "actions/runs/\(id)/jobs"
            case .annotations(let id): "check-runs/\(id)/annotations"
            case .artifacts(let id): "actions/runs/\(id)/artifacts"
            }
        }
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
    func report<T: Decodable & Sendable>(_ query: WorkflowReport.Query, as: T.Type) async throws -> T {
        let data = try await fetch(repositoryRequest(query.path, listing: true))
        return try JSONDecoder().decode(T.self, from: data)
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
