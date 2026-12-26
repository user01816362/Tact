import SwiftUI
import UserNotifications

struct ProfileSettings: View {
    @Environment(Profiles.self) private var profiles
    @Environment(Workspace.self) private var workspace
    @State private var name = ""
    @State private var creating = false
    @State private var editing = false
    @State private var clearing = false
    @State private var notificationNotice = ""
    @State private var storageNotice = ""

    var body: some View {
        Form {
            ProfileSelectionSection()
            ProfileManagementSection(name: $name, creating: $creating, editing: $editing)
            OperatingSystemSettingsSection()
            NotificationSettingsSection(notice: $notificationNotice)
            StorageSummary()
            StorageControlsSection(notice: $storageNotice, clearing: $clearing)
        }
        .navigationTitle(profiles.name)
        .navigationBarTitleDisplayMode(.inline)
        .alert(creating ? "New profile" : "Rename profile", isPresented: $editing) {
            TextField("Name", text: $name)
            Button("Cancel", role: .cancel) { }
            Button("Save") {
                let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
                if creating { profiles.create(clean) }
                else { profiles.rename(clean) }
            }
            .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .confirmationDialog("Delete all conversations in this profile?", isPresented: $clearing, titleVisibility: .visible) {
            Button("Delete conversations", role: .destructive) {
                workspace.data.chats.removeAll()
                for index in (workspace.data.rooms ?? []).indices {
                    workspace.data.rooms?[index].messages.removeAll()
                }
                workspace.selected = nil
                workspace.draft = ""
                workspace.save()
            }
        } message: {
            Text("This removes agent chats and group messages. Files and profile settings stay in place.")
        }
    }
}

private struct OperatingSystemSettingsSection: View {
    var body: some View {
        Section("Operating systems") {
            NavigationLink {
                SystemsView()
            } label: {
                Label("System images and sources", systemImage: "externaldrive")
            }
        }
    }
}

private struct ProfileSelectionSection: View {
    @Environment(Profiles.self) private var profiles

    var body: some View {
        Section {
            ForEach(profiles.entries) { entry in
                Button {
                    if entry.id != profiles.current { profiles.select(entry.id) }
                } label: {
                    HStack(spacing: 12) {
                        Label(
                            entry.name,
                            systemImage: entry.id == profiles.current ? "checkmark.circle.fill" : "person.circle"
                        )
                        .foregroundStyle(.primary)
                        Spacer(minLength: 12)
                        Text(profiles.status(entry.id).isEmpty ? "Ready" : profiles.status(entry.id))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        } header: {
            Text("Profiles and active work")
        } footer: {
            Text("Chats, agent files, browser data, and settings stay separate for each profile.")
        }
    }
}

private struct ProfileManagementSection: View {
    @Environment(Profiles.self) private var profiles
    @Binding var name: String
    @Binding var creating: Bool
    @Binding var editing: Bool

    var body: some View {
        Section("Manage profiles") {
            Button("Create profile", systemImage: "plus") {
                name = ""
                creating = true
                editing = true
            }
            Button("Rename current profile", systemImage: "pencil") {
                name = profiles.name
                creating = false
                editing = true
            }
        }
    }
}

private struct NotificationSettingsSection: View {
    @Environment(Workspace.self) private var workspace
    @Binding var notice: String

    var body: some View {
        Section {
            Toggle("Task results and approvals", isOn: Binding(
                get: { workspace.data.notifications == true },
                set: { value in
                    Task {
                        if value {
                            let granted = try? await UNUserNotificationCenter.current()
                                .requestAuthorization(options: [.alert, .sound])
                            workspace.data.notifications = granted == true
                            if granted != true { notice = "Allow notifications in iOS Settings." }
                        } else {
                            workspace.data.notifications = false
                        }
                        workspace.save()
                    }
                }
            ))
            if !notice.isEmpty {
                Label(notice, systemImage: "info.circle")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("Notifications")
        } footer: {
            Text("Notifications can report a finished run or a request waiting for your approval.")
        }
    }
}

private struct StorageControlsSection: View {
    @Environment(Workspace.self) private var workspace
    @Binding var notice: String
    @Binding var clearing: Bool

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
            if !notice.isEmpty {
                Label(notice, systemImage: "info.circle")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("Cleanup")
        } footer: {
            Text("Cache removal does not delete browser cookies, agent files, or Library files.")
        }
    }
}

private struct StorageSummary: View {
    @Environment(Workspace.self) private var workspace
    @State private var sizes: [URL: Int64] = [:]

    private var locations: [URL] {
        [workspace.documents, workspace.root.appending(path: "Workspace.json")] + workspace.data.agents.map {
            AgentTools(id: $0.id, base: workspace.root).root
        }
    }

    var body: some View {
        let turns = workspace.data.chats.flatMap(\.turns)
        let paths = locations

        Section("Usage") {
            LabeledContent("Conversations", value: workspace.data.chats.filter { !$0.turns.isEmpty }.count.formatted())
            LabeledContent("Messages", value: turns.count.formatted())
            LabeledContent("Library files", value: byteCount(locations[0]))
            LabeledContent("History and settings", value: byteCount(locations[1]))
            ForEach(workspace.data.agents) { agent in
                let chats = workspace.data.chats.filter { $0.agent.id == agent.id }
                let directory = AgentTools(id: agent.id, base: workspace.root).root
                DisclosureGroup(agent.name) {
                    LabeledContent("Files and memory", value: byteCount(directory))
                    LabeledContent("Messages", value: chats.flatMap(\.turns).count.formatted())
                    NavigationLink("Manage agent files") {
                        AgentWorkspace(agent: agent)
                    }
                }
            }
        }
        .task(id: paths) {
            sizes = await Task.detached(priority: .utility) {
                var totals: [URL: Int64] = [:]
                for url in paths {
                    let children = (try? FileManager.default.contentsOfDirectory(
                        at: url,
                        includingPropertiesForKeys: [.fileSizeKey]
                    )) ?? [url]
                    totals[url] = children.reduce(Int64(0)) { total, item in
                        total + Int64((try? item.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
                    }
                }
                return totals
            }.value
        }
    }

    private func byteCount(_ url: URL) -> String {
        sizes[url]?.formatted(.byteCount(style: .file)) ?? "Calculating…"
    }
}
