import Foundation

struct GroupSetup {
    var id: UUID?
    var leader: UUID?
    var name = ""
    var members: [UUID] = []

    init(room: BotRoom? = nil, including bot: UUID? = nil) {
        id = room?.id
        leader = room?.leader
        name = room?.name ?? ""
        members = room?.members ?? (bot.map { [$0] } ?? [])
    }

    var valid: Bool { (leader.map { members.contains($0) } ?? true) && (2...6).contains(members.count) && Set(members).count == members.count }

    func suggestedName(_ roster: [Agent]) -> String {
        let names = members.compactMap { id in roster.first { $0.id == id }?.name }
        guard names.count > 1 else { return "Group name" }
        let pair = names.prefix(2).joined(separator: " & ")
        return names.count == 2 ? pair : "\(pair) +\(names.count - 2)"
    }

    mutating func toggle(_ id: UUID) {
        if let i = members.firstIndex(of: id) {
            members.remove(at: i)
            if leader == id { leader = nil }
        }
        else if members.count < 6 { members.append(id) }
    }
}
