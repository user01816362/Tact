import Foundation
import WebKit

extension Workspace {
    // Fill a single visible search box. Do not dispatch events, submit or return existing values.
    func fillSearch(_ fields: [String: String], owner: Identity, chat: UUID, agent: Agent) async throws -> ToolOutput {
        guard let session = pages[owner.id], session.conversation == chat, !session.closed,
              session.site == agent.allowedSite, let address = fields["url"], let url = URL(string: address),
              session.site.allowsNavigation(to: url), session.page.url == url, !session.page.isLoading,
              let query = fields["query"], (1...512).contains(query.utf8.count),
              !query.contains(where: { $0.isNewline }) else { throw Provider.Failure.changed }
        let result = try await session.page.callJavaScript("""
            if (location.href !== expected) return false;
            const boxes = [...document.querySelectorAll('input[type="search"]')].filter(el =>
                el.checkVisibility({opacityProperty:true, visibilityProperty:true}) &&
                !el.disabled && !el.readOnly && !el.value && !el.closest('[inert]') &&
                (!el.autocomplete || el.autocomplete === 'off'));
            if (boxes.length !== 1) return false;
            const box = boxes[0], rect = box.getBoundingClientRect();
            if (document.elementFromPoint(rect.x+rect.width/2, rect.y+rect.height/2) !== box) return false;
            box.value = query;
            return box.value === query;
            """, arguments: ["expected": address, "query": query], contentWorld: .defaultClient)
        try Task.checkCancellation()
        guard pages[owner.id]?.id == session.id, !session.closed, session.page.url == url else { throw Provider.Failure.changed }
        return result as? Bool == true ? .success("Search text filled. User must submit.") : .failure("No single eligible search field.")
    }
}
