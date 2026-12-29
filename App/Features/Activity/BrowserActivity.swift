import SwiftUI
import WebKit

struct BrowserActivity: View {
    @Environment(Workspace.self) private var workspace

    var body: some View {
        if !workspace.pages.isEmpty {
            Section("Browser") {
                ForEach(workspace.data.participants) { identity in
                    if let session = workspace.pages[identity.id] {
                        NavigationLink {
                            WatchedPage(session: session, name: identity.name)
                        } label: {
                            VStack(alignment: .leading) {
                                Label(identity.name, systemImage: "safari")
                                Text(verbatim: session.site.host ?? "").font(.caption).foregroundStyle(.secondary)
                                if session.page.isLoading { ProgressView(value: session.page.estimatedProgress) }
                            }
                        }
                        .swipeActions {
                            Button("Close", role: .destructive) { workspace.closePage(session) }
                        }
                    }
                }
            }
        }
    }
}

private struct WatchedPage: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss
    let session: BrowserSession
    let name: String

    var body: some View {
        VStack(spacing: 0) {
            Text(verbatim: session.site.host ?? "").font(.caption).padding(.vertical, 6)
            if session.page.isLoading { ProgressView(value: session.page.estimatedProgress) }
            WebView(session.page)
        }
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button("Close page", systemImage: "xmark") { workspace.closePage(session) }
        }
        .onChange(of: session.closed) { if session.closed { dismiss() } }
    }
}
