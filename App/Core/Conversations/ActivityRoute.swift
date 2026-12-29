import Foundation

struct ActivityRoute: Hashable, Sendable {
    let profile: UUID
    let conversation: UUID
    let task: UUID
    let approval: UUID?

    var identifier: String {
        [profile, conversation, task, approval].compactMap { $0?.uuidString }.joined(separator: "/")
    }

    init(profile: UUID, conversation: UUID, task: UUID, approval: UUID? = nil) {
        self.profile = profile
        self.conversation = conversation
        self.task = task
        self.approval = approval
    }

    init?(_ identifier: String) {
        let parts = identifier.split(separator: "/", omittingEmptySubsequences: false)
        guard (3...4).contains(parts.count) else { return nil }
        let ids = parts.compactMap { UUID(uuidString: String($0)) }
        guard ids.count == parts.count else { return nil }
        self.init(profile: ids[0], conversation: ids[1], task: ids[2], approval: ids.count == 4 ? ids[3] : nil)
    }
}
