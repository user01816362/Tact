import Foundation

struct GroupSetup {
    var id: UUID?
    var name = ""
    var members: [UUID] = []

    init(room: BotRoom? = nil, including bot: UUID? = nil) {
        id = room?.id
        name = room?.name ?? ""
        members = room?.members ?? (bot.map { [$0] } ?? [])
    }

    var valid: Bool { (2...6).contains(members.count) && Set(members).count == members.count }

    func suggestedName(_ roster: [Agent]) -> String {
        let names = members.compactMap { id in roster.first { $0.id == id }?.name }
        guard names.count > 1 else { return "Group name" }
        let pair = names.prefix(2).joined(separator: " & ")
        return names.count == 2 ? pair : "\(pair) +\(names.count - 2)"
    }

    mutating func toggle(_ id: UUID) {
        if let i = members.firstIndex(of: id) { members.remove(at: i) }
        else if members.count < 6 { members.append(id) }
    }
}

extension Workspace {
    func saveGroup(_ setup: GroupSetup) -> UUID? {
        guard setup.valid else { return nil }
        let old = data.rooms
        var rooms = old ?? []
        let index = rooms.firstIndex { $0.id == setup.id }
        if let id = setup.id, index == nil || running == id { return nil }
        let former = index.map { rooms[$0].members } ?? []
        guard setup.members.allSatisfy({ former.contains($0) || data.bot($0)?.paused == false }) else {
            issue = "Choose available bots and try again."
            return nil
        }
        let clean = setup.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = clean.isEmpty ? setup.suggestedName(data.participants) : clean
        var room = index.map { rooms[$0] } ?? BotRoom(name: name, members: setup.members)
        room.name = name
        room.members = setup.members
        if let index { rooms[index] = room } else { rooms.append(room) }
        data.rooms = rooms
        guard save() else { data.rooms = old; return nil }
        return room.id
    }

    func togglePin(_ room: BotRoom) {
        guard let i = data.rooms?.firstIndex(where: { $0.id == room.id }) else { return }
        data.rooms?[i].pinned = room.pinned != true
        if !save() { data.rooms?[i].pinned = room.pinned }
    }
}
