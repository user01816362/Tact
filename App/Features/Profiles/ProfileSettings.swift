import SwiftUI
import UserNotifications

struct ProfileSettings: View {
    @Environment(Profiles.self) private var profiles
    @Environment(Workspace.self) private var workspace
    @State private var name = ""
    @State private var creating = false
    @State private var editing = false
    @State private var clearing = false
    @State private var notice = ""

    var body: some View {
        List {
            Section("Switch profile") {
                ForEach(profiles.entries) { entry in
                    Button {
                        if entry.id != profiles.current { profiles.select(entry.id) }
                    } label: {
                        HStack {
                            Label(entry.name, systemImage: entry.id == profiles.current ? "checkmark.circle.fill" : "person.circle")
                            Spacer()
                            Text(profiles.status(entry.id)).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                Button("New profile", systemImage: "plus") {
                    name = ""
                    creating = true
                    editing = true
                }
                Button("Rename profile", systemImage: "pencil") {
                    name = profiles.name
                    creating = false
                    editing = true
                }
            }
            Section("Notifications") {
                Toggle("Task results and approvals", isOn: Binding(get: { workspace.data.notifications == true }, set: { value in
                    Task {
                        if value {
                            let granted = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
                            workspace.data.notifications = granted == true
                            if granted != true { notice = "Allow notifications in iOS Settings." }
                        } else { workspace.data.notifications = false }
                        workspace.save()
                    }
                }))
            }
            Section("Storage") {
                StorageSummary()
                Toggle("Clear browser cache on launch", isOn: Binding(get: { workspace.data.clearCache == true }, set: {
                    workspace.data.clearCache = $0
                    workspace.save()
                }))
                Button("Clear browser cache") {
                    workspace.clearBrowserCache()
                    notice = "Requested cache removal. Cookies and files are kept."
                }
                Button("Clear conversation history", role: .destructive) { clearing = true }
                    .disabled(workspace.running != nil)
                if !notice.isEmpty { Text(notice).font(.footnote) }
            }
        }
        .navigationTitle(profiles.name)
        .alert(creating ? "New profile" : "Rename profile", isPresented: $editing) {
            TextField("Name", text: $name)
            Button("Cancel", role: .cancel) {}
            Button("Save") {
                let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
                if creating { profiles.create(clean) } else { profiles.rename(clean) }
            }.disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .confirmationDialog("Delete all chats in this profile?", isPresented: $clearing, titleVisibility: .visible) {
            Button("Delete chats", role: .destructive) {
                workspace.data.chats.removeAll()
                for i in (workspace.data.rooms ?? []).indices { workspace.data.rooms?[i].messages.removeAll() }
                workspace.selected = nil
                workspace.draft = ""
                workspace.save()
            }
        }
    }
}

private struct StorageSummary: View {
    @Environment(Workspace.self) private var workspace
    @State private var sizes: [URL: Int64] = [:]

    var body: some View {
        let turns = workspace.data.chats.flatMap(\.turns)
        let locations = [workspace.documents, workspace.root.appending(path: "Workspace.json")] + workspace.data.agents.map {
            AgentTools(id: $0.id, base: workspace.root).root
        }
        LabeledContent("Chats", value: workspace.data.chats.filter { !$0.turns.isEmpty }.count.formatted())
        LabeledContent("Prompts", value: turns.count.formatted())
        LabeledContent("Library", value: bytes(locations[0]))
        LabeledContent("History and settings", value: bytes(locations[1]))
        ForEach(workspace.data.agents) { agent in
            let chats = workspace.data.chats.filter { $0.agent.id == agent.id }
            let directory = AgentTools(id: agent.id, base: workspace.root).root
            DisclosureGroup(agent.name) {
                LabeledContent("Files and memory", value: bytes(directory))
                LabeledContent("Prompts", value: chats.flatMap(\.turns).count.formatted())
                NavigationLink("Manage files and memory") { AgentWorkspace(agent: agent) }
            }
        }
        .task(id: locations) {
            sizes = await Task.detached(priority: .utility) {
                var totals: [URL: Int64] = [:]
                for url in locations {
                    let files = (try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: [.fileSizeKey])) ?? [url]
                    totals[url] = files.reduce(Int64(0)) { total, item in
                        total + Int64((try? item.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
                    }
                }
                return totals
            }.value
        }
    }

    private func bytes(_ url: URL) -> String {
        sizes[url]?.formatted(.byteCount(style: .file)) ?? "…"
    }
}
