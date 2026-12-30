import AppKit
import WebKit

@MainActor
enum WorkerBrowser {
    // A fixed, network-denied document keeps untrusted markup in an inert template.
    // The page cannot supply script or navigate the worker's browser.
    static func extract(_ html: String) async throws -> String {
        _ = NSApplication.shared
        var config = WebPage.Configuration()
        config.websiteDataStore = .nonPersistent()
        let page = WebPage(configuration: config)
        defer { page.stopLoading() }
        let document = """
        <!doctype html><meta http-equiv="Content-Security-Policy"
          content="default-src 'none'; form-action 'none'; base-uri 'none'"><body></body>
        """
        for try await _ in page.load(html: document) { try Task.checkCancellation() }
        let value = try await page.callJavaScript("""
            const template = document.createElement("template");
            template.innerHTML = source;
            const root = template.content;
            root.querySelectorAll("script,style,noscript,template,iframe,object,embed,form,input,textarea,[hidden],[aria-hidden=true]")
                .forEach(node => node.remove());
            const main = root.querySelector("main,article,[role=main]") || root;
            const title = root.querySelector("title")?.textContent || "";
            return (title + " " + main.textContent).replace(/\\s+/g, " ").trim().slice(0, 12000);
            """, arguments: ["source": html], contentWorld: .defaultClient)
        guard let text = value as? String, !text.isEmpty else { throw URLError(.cannotParseResponse) }
        return text
    }
}
