import Foundation

extension Workspace {
    func recordWork(in conversation: UUID, status: String) {
        let chat = data.chats.first { $0.id == conversation }
        guard let taskID = chat?.turns.last?.id ??
            data.rooms?.first(where: { $0.id == conversation })?.messages.last?.task else { return }
        let receipt = WorkReceipt(conversation: conversation, task: taskID, status: chat?.turns.last?.activityStatus ?? status)
        recentWork.removeAll { $0.task == taskID }
        recentWork.insert(receipt, at: 0)
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(12))
            self?.recentWork.removeAll { $0.id == receipt.id }
        }
    }
}
