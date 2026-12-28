import Foundation

enum ToolDecision: Sendable {
    case allowOnce
    case deny(String)

    var approved: Bool {
        if case .allowOnce = self { return true }
        return false
    }

    var refusal: String {
        guard case let .deny(text) = self else { return "" }
        let feedback = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return feedback.isEmpty ? "Denied by user." : "Denied by user. Feedback: " + String(feedback.prefix(500))
    }
}

struct ToolReview: Identifiable {
    var id: UUID { step.id }
    let owner: Identity
    let step: ToolStep
    let agentName: String
    let arguments: String
}

extension Workspace {
    func decide(_ result: ToolDecision) {
        review = nil
        presentation = nil
        let pending = decision
        decision = nil
        pending?.resume(returning: result)
    }
}
