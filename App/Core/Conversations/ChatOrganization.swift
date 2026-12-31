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
