import SwiftUI

struct SavedPages: View {
    @Environment(Workspace.self) private var workspace
    @State private var selected: SavedPage?

    var body: some View {
        let saved = workspace.data.savedPages ?? []
        if !saved.isEmpty {
            Section("Saved pages") {
                ForEach(saved) { item in
                    let pair = workspace.savedPageOwner(item)
                    Button { selected = item } label: {
                        VStack(alignment: .leading) {
                            Text(verbatim: pair?.1.name ?? String(localized: "Access unavailable"))
                            Text(verbatim: item.url.absoluteString).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                        }
                    }
                    .disabled(pair == nil || workspace.pages[item.id] != nil)
                    .swipeActions {
                        Button("Remove", role: .destructive) {
                            let old = workspace.data.savedPages
                            workspace.data.savedPages?.removeAll { $0.id == item.id }
                            if !workspace.save() { workspace.data.savedPages = old }
                        }
                    }
                }
            }
            .confirmationDialog("Reopen in the original conversation?", isPresented: Binding(
                get: { selected != nil }, set: { if !$0 { selected = nil } }
            ), titleVisibility: .visible, presenting: selected) { item in
                Button("Open") { Task { await workspace.reopenPage(item) } }
            } message: { item in Text(verbatim: item.url.absoluteString) }
        }
    }
}
