import Foundation
import WebKit

@MainActor @Observable
final class BrowserSession: Identifiable {
    let id = UUID()
    let page: WebPage
    let conversation: UUID
    let owner: Identity
    let site: URL
    private(set) var closed = false

    init(owner: Identity, site: URL, conversation: UUID, exactPage: URL? = nil) {
        self.conversation = conversation
        self.owner = owner
        self.site = site
        var configuration = WebPage.Configuration()
        configuration.websiteDataStore = BrowserStore.store(for: owner.id)
        page = WebPage(configuration: configuration, navigationDecider: SitePolicy(site: site, exactPage: exactPage))
    }

    func close() {
        closed = true
        page.stopLoading()
    }
}

private struct SitePolicy: WebPage.NavigationDeciding {
    let site: URL
    let exactPage: URL?

    @MainActor
    func decidePolicy(for action: WebPage.NavigationAction,
                      preferences: inout WebPage.NavigationPreferences) async -> WKNavigationActionPolicy {
        guard let url = action.request.url, site.allowsNavigation(to: url) else { return .cancel }
        if let exactPage, url != exactPage || action.request.httpMethod != "GET" { return .cancel }
        return .allow
    }
}

extension Workspace {
    func closeRevokedPages() {
        for session in Array(pages.values) {
            guard let agent = session.owner.resolve(in: data),
                  agent.allowedSite == session.site, agent.permittedTools.contains(where: { $0.id == "browser_open" }),
                  data.bot(agent.id)?.paused != true else {
                closePage(session)
                continue
            }
        }
    }

    func closePage(_ session: BrowserSession) {
        session.close()
        if pages[session.owner.id]?.id == session.id { pages[session.owner.id] = nil }
    }

    func openPage(_ address: String, for owner: Identity, agent: Agent, conversation: UUID) async throws -> ToolOutput {
        guard let site = agent.allowedSite, let url = URL(string: address),
              address.utf8.count <= 4096, site.allowsNavigation(to: url) else {
            return .failure("Use the exact HTTPS origin allowed in Tool access.")
        }
        if let old = pages[owner.id] { closePage(old) }
        guard pages.count < 4 else { return .failure("Close a browser page in Activity first.") }
        let session = BrowserSession(owner: owner, site: site, conversation: conversation)
        pages[owner.id] = session
        do {
            for try await _ in session.page.load(URLRequest(url: url, timeoutInterval: 45)) {
                try Task.checkCancellation()
                guard !session.closed else { return .failure("Page closed.") }
            }
            guard !session.closed, let final = session.page.url, site.allowsNavigation(to: final) else {
                return .failure("Navigation stopped.")
            }
            return .success("Opened in Activity. Page title (untrusted): " + String(session.page.title.prefix(256)))
        } catch {
            closePage(session)
            try Task.checkCancellation()
            return .failure("Page closed or navigation failed.")
        }
    }
}
