import Foundation
import WebKit

struct SavedPage: Codable, Identifiable {
    let id: UUID
    let chat: UUID
    let url: URL
    var watch: PageWatch?
}

extension Workspace {
    func savedPageOwner(_ entry: SavedPage) -> (Identity, Agent)? {
        guard let owner = data.identity(for: entry.id),
              let chat = data.chats.first(where: { $0.id == entry.chat && owner.owns($0) }),
              data.bot(owner.id)?.paused != true else { return nil }
        let agent = sessionAgent(chat.agent, in: chat)
        guard agent.permittedTools.contains(where: { $0.id == "browser_open" }),
              agent.allowedSite?.allowsNavigation(to: entry.url) == true,
              entry.url.absoluteString.utf8.count <= 4096, entry.url.query == nil, entry.url.fragment == nil else { return nil }
        return (owner, agent)
    }

    func rememberPage(_ session: BrowserSession) {
        guard let url = session.page.url, !session.page.isLoading, !session.closed,
              pages[session.owner.id]?.id == session.id, url.absoluteString.utf8.count <= 4096 else { return }
        let item = SavedPage(id: session.owner.id, chat: session.conversation, url: url)
        guard savedPageOwner(item) != nil else { return }
        let old = data.savedPages
        data.savedPages = (old ?? []).filter { $0.id != item.id } + [item]
        if !save() { data.savedPages = old }
    }

    func reopenPage(_ item: SavedPage) async {
        guard let (owner, agent) = savedPageOwner(item), pages[owner.id] == nil,
              data.savedPages?.contains(where: { $0.id == item.id && $0.chat == item.chat && $0.url == item.url }) == true
        else { return }
        do {
            let result = try await openPage(item.url.absoluteString, for: owner, agent: agent, conversation: item.chat)
            if result.failed { issue = String(localized: "Could not reopen this page.") }
        } catch { if !Task.isCancelled { issue = error.localizedDescription } }
    }
}
