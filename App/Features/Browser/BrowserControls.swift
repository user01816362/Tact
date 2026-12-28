import SwiftUI
import WebKit

struct BrowserControls: ToolbarContent {
    let page: WebPage

    var body: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button("Previous page", systemImage: "chevron.backward") {
                if let item = page.backForwardList.backList.last { page.load(item) }
            }
            .disabled(page.backForwardList.backList.isEmpty)
            Button("Next page", systemImage: "chevron.forward") {
                if let item = page.backForwardList.forwardList.first { page.load(item) }
            }
            .disabled(page.backForwardList.forwardList.isEmpty)
            if page.isLoading {
                Button("Stop", systemImage: "xmark") { page.stopLoading() }
            } else {
                Button("Reload", systemImage: "arrow.clockwise") { page.reload() }
                    .disabled(page.url == nil)
            }
            if let url = page.url, url.isBrowserPage { ShareLink(item: url) }
        }
    }
}
