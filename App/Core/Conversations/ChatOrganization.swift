import Foundation

enum ChatFilter: Hashable {
    case all, favorites, unfiled, folder(String)

    func includes(_ chat: Conversation) -> Bool {
        switch self {
        case .all: true
        case .favorites: chat.favorite == true
        case .unfiled: chat.folder == nil
        case .folder(let name): chat.folder == name
        }
    }
}

extension ChatFilter {
    var title: String {
        switch self {
        case .all: String(localized: "History")
        case .favorites: String(localized: "Favorites")
        case .unfiled: String(localized: "Unfiled")
        case .folder(let name): name
        }
    }
}

enum ChatFolders {
    static func clean(_ value: String) -> String? {
        let name = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, name.count <= 64, name.rangeOfCharacter(from: .controlCharacters) == nil else { return nil }
        return name
    }

    static func available(_ value: String, replacing old: String, among names: [String]) -> Bool {
        guard let clean = clean(value), old != clean else { return false }
        return !names.contains { $0 != old && $0.localizedCaseInsensitiveCompare(clean) == .orderedSame }
    }

    static func update(_ chats: inout [Conversation], within ids: Set<UUID>, folder: String, to name: String?) {
        for index in chats.indices where ids.contains(chats[index].id) &&
            !chats[index].isChannel && chats[index].folder == folder {
            chats[index].folder = name
        }
    }
}
