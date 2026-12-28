import SwiftUI

struct ManageProfiles: View {
    @Environment(Profiles.self) private var profiles
    @State private var name = ""
    @State private var creating = false
    @State private var editing = false

    var body: some View {
        Form {
            ProfileSelectionSection()
            ProfileManagementSection(name: $name, creating: $creating, editing: $editing)
        }
        .navigationTitle("Profiles")
        .navigationBarTitleDisplayMode(.inline)
        .alert(creating ? String(localized: "New profile") : String(localized: "Rename profile"), isPresented: $editing) {
            TextField("Name", text: $name)
            Button("Cancel", role: .cancel) { }
            Button("Save") {
                let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
                if creating { profiles.create(clean) }
                else { profiles.rename(clean) }
            }
            .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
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
                        let status = profiles.status(entry.id)
                        if !status.isEmpty {
                            Text(DisplayText.label(status)).font(.caption).foregroundStyle(.secondary)
                        }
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
