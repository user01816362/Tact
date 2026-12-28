import SwiftUI

struct StorageSettings: View {
    var body: some View {
        Form {
            StorageSummary()
            StorageControlsSection()
        }
        .navigationTitle("Storage and usage")
    }
}

private struct StorageControlsSection: View {
    @Environment(Workspace.self) private var workspace
    @State private var notice = ""
    @State private var clearing = false

    var body: some View {
        Section {
            Toggle("Clear browser cache on launch", isOn: Binding(
                get: { workspace.data.clearCache == true },
                set: {
                    workspace.data.clearCache = $0
                    workspace.save()
                }
            ))
            Button("Clear browser cache", systemImage: "trash") {
                workspace.clearBrowserCache()
                notice = "Cache removal requested. Cookies and files are kept."
            }
            Button("Clear conversation history", systemImage: "trash", role: .destructive) {
                clearing = true
            }
            .disabled(workspace.running != nil)
            .confirmationDialog("Clear history for \(workspace.noticeName)?", isPresented: $clearing, titleVisibility: .visible) {
                Button("Delete conversations", role: .destructive) { workspace.clearHistory() }
            } message: {
                Text("This removes chats, bot conversations, group messages and drafts. Groups, memory and files stay in place.")
            }
            if !notice.isEmpty {
                Label(DisplayText.label(notice), systemImage: "info.circle")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("Cleanup")
        } footer: {
            Text("Clearing the cache keeps cookies and files.")
        }
    }
}
