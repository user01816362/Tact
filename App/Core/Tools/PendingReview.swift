import Foundation
import UserNotifications

struct PendingReview: Identifiable {
    let conversation: UUID
    let route: ActivityRoute
    let request: ToolReview
    let continuation: CheckedContinuation<ToolDecision, Never>
    var id: UUID { request.id }
}

extension Workspace {
    var review: ToolReview? { pendingReviews.first?.request }

    func activeRun(_ id: UUID) -> Bool {
        running == id || parallelReplies[id] != nil
    }

    func pendingReview(in conversation: UUID?) -> ToolReview? {
        pendingReviews.first { $0.conversation == conversation }?.request
    }

    func ask(_ request: ToolReview, in conversation: UUID) async -> ToolDecision {
        guard !Task.isCancelled, activeRun(conversation), pendingReview(in: conversation) == nil,
              let turn = data.chats.first(where: { $0.id == conversation })?.turns.last else { return .deny("") }
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                let route = ActivityRoute(profile: profile, conversation: conversation, task: turn.id, approval: request.id)
                pendingReviews.append(PendingReview(conversation: conversation, route: route, request: request,
                                                    continuation: continuation))
                TaskIndicator.review(turn.id, waiting: true)
                notify("Approval needed", route: route)
                if presentation == nil { presentation = .toolReview(request) }
            }
        } onCancel: {
            Task { @MainActor [weak self] in self?.resolve(request.id, with: .deny("")) }
        }
    }

    func resolve(_ id: UUID, with result: ToolDecision) {
        guard let index = pendingReviews.firstIndex(where: { $0.id == id }) else { return }
        let pending = pendingReviews.remove(at: index)
        if case .toolReview(let displayed) = presentation, displayed.id == id { presentation = nil }
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [pending.route.identifier])
        center.removeDeliveredNotifications(withIdentifiers: [pending.route.identifier])
        TaskIndicator.review(pending.route.task, waiting: false)
        pending.continuation.resume(returning: result)
    }

    func decide(_ result: ToolDecision) {
        if let pending = pendingReview(in: running) { resolve(pending.id, with: result) }
    }
}
