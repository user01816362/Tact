import Foundation

extension Workspace {
    func saveGroup(_ setup: GroupSetup) -> UUID? {
        guard setup.valid else { return nil }
        let old = data.rooms
        var rooms = old ?? []
        let index = rooms.firstIndex { $0.id == setup.id }
        if let id = setup.id, index == nil || running == id { return nil }
        let former = index.map { rooms[$0].members } ?? []
        guard setup.members.allSatisfy({ data.bot($0) != nil && (former.contains($0) || data.bot($0)?.paused == false) }) else {
            issue = "Choose available bots and try again."
            return nil
        }
        let clean = setup.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = clean.isEmpty ? setup.suggestedName(data.botIdentities) : clean
        var room = index.map { rooms[$0] } ?? BotRoom(name: name, members: setup.members)
        room.name = name
        room.members = setup.members
        room.leader = setup.leader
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
