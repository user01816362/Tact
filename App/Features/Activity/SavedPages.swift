import SwiftUI

struct SavedPages: View {
    @Environment(Workspace.self) private var workspace
    @State private var approval: SavedPage?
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
                    if let watch = item.watch {
                        VStack(alignment: .leading) {
                            if let title = watch.title { Text(verbatim: title).lineLimit(2) }
                            if watch.failed { Text("Last check failed") }
                            if let date = watch.checked { LabeledContent("Last checked") { Text(date, style: .relative) } }
                            if let date = watch.changed { LabeledContent("Title changed") { Text(date, style: .relative) } }
                            Button("Stop checking", role: .destructive) { workspace.setWatch(nil, on: item) }
                        }.font(.subheadline)
                    }
                }
            }
            .alert("Check this page every 15 minutes?", isPresented: Binding(
                get: { approval != nil }, set: { if !$0 { approval = nil } }
            ), presenting: approval) { item in
                Button("Start checking") { workspace.setWatch(PageWatch(), on: item) }
                Button("Cancel", role: .cancel) {}
            } message: { item in
                Text(verbatim: item.url.absoluteString + "\n" + String(localized: "While this profile is open, Tact loads this page with its saved cookies and stores the latest title. Site scripts can run."))
            }
            .confirmationDialog("Reopen in the original conversation?", isPresented: Binding(
                get: { selected != nil }, set: { if !$0 { selected = nil } }
            ), titleVisibility: .visible, presenting: selected) { item in
                if item.watch == nil { Button("Watch page title") { approval = item } }
                Button("Open") { Task { await workspace.reopenPage(item) } }
            } message: { item in Text(verbatim: item.url.absoluteString) }
        }
    }
}
