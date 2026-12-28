import SwiftUI

struct ReplyLinks: ViewModifier {
    @Environment(Workspace.self) private var workspace
    @State private var page: Page?

    private struct Page: Identifiable {
        let id: URL
    }

    func body(content: Content) -> some View {
        content
            .environment(\.openURL, OpenURLAction { url in
                guard url.isBrowserPage else { return .discarded }
                page = Page(id: url)
                return .handled
            })
            .sheet(item: $page) { selected in
                NavigationStack {
                    ProfileBrowser(id: workspace.profile, url: selected.id)
                        .navigationTitle(selected.id.host ?? String(localized: "Browser"))
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("Close") { page = nil }
                            }
                            ToolbarItem(placement: .primaryAction) {
                                ShareLink(item: selected.id)
                            }
                        }
                }
            }
    }
}
