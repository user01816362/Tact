import Foundation
import WebKit

struct PageWatch: Codable {
    var id = UUID()
    var title: String?
    var checked: Date?
    var changed: Date?
    var failed = false
}

extension Workspace {
    var pageWatchIDs: [UUID] {
        (data.savedPages ?? []).compactMap { item in
            guard let watch = item.watch, savedPageOwner(item) != nil else { return nil }
            return watch.id
        }
    }

    func setWatch(_ watch: PageWatch?, on item: SavedPage) {
        guard watch == nil || savedPageOwner(item) != nil,
              let index = data.savedPages?.firstIndex(where: {
                  $0.id == item.id && $0.chat == item.chat && $0.url == item.url && $0.watch?.id == item.watch?.id
              }) else { return }
        let old = data.savedPages
        data.savedPages?[index].watch = watch
        if !save() { data.savedPages = old }
    }

    func checkSavedPages() async {
        for item in data.savedPages ?? [] {
            guard !Task.isCancelled else { return }
            guard var watch = item.watch, pageWatchIDs.contains(watch.id),
                  watch.checked.map({ Date().timeIntervalSince($0) >= 900 }) ?? true,
                  pages[item.id] == nil, pages.count < 4,
                  let (owner, agent) = savedPageOwner(item), let site = agent.allowedSite else { continue }
            let session = BrowserSession(owner: owner, site: site, conversation: item.chat, exactPage: item.url)
            pages[item.id] = session
            defer { closePage(session) }
            watch.failed = true
            do {
                for try await _ in session.page.load(URLRequest(url: item.url, timeoutInterval: 30)) {
                    try Task.checkCancellation()
                    guard !session.closed else { break }
                }
                if !session.closed, session.page.url == item.url {
                    let title = String(session.page.title.prefix(256))
                    if let previous = watch.title, previous != title { watch.changed = Date() }
                    watch.title = title
                    watch.failed = false
                }
            } catch { if Task.isCancelled { return } }
            guard !Task.isCancelled, !session.closed, pages[item.id]?.id == session.id else { continue }
            watch.checked = Date()
            setWatch(watch, on: item)
        }
    }
}
