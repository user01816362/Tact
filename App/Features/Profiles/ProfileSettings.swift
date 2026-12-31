import SwiftUI

struct ProfileSettings: View {
    @Environment(Profiles.self) private var profiles
    @Environment(Workspace.self) private var workspace

    var body: some View {
        Form {
            Section {
                NavigationLink {
                    ManageProfiles()
                } label: {
                    Label {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(profiles.name).font(.headline)
                            Text("Manage profiles").font(.subheadline).foregroundStyle(.secondary)
                        }
                    } icon: {
                        Image(systemName: "person.crop.circle").font(.title2)
                    }
                }
            }
            Section {
                NavigationLink {
                    ChatLayoutSettings()
                } label: {
                    Label("Chat layout", systemImage: "rectangle.bottomthird.inset.filled")
                }
                NavigationLink {
                    ProviderSettings()
                } label: {
                    Label("Provider and model", systemImage: "cpu")
                }
                NavigationLink {
                    DictationSettings()
                } label: {
                    Label("Voice and dictation", systemImage: "waveform")
                }
                NavigationLink {
                    SystemsView()
                } label: {
                    Label("Operating systems", systemImage: "externaldrive")
                }
                NavigationLink {
                    CompilerSettings()
                } label: {
                    Label("Developer tools", systemImage: "hammer")
                }
                NavigationLink {
                    NotificationSettings()
                } label: {
                    Label("Notifications", systemImage: "bell")
                }
                NavigationLink { TransferSettings() } label: {
                    Label("Transfer settings", systemImage: "square.and.arrow.down")
                }
                NavigationLink {
                    StorageSettings()
                } label: {
                    Label("Storage and usage", systemImage: "internaldrive")
                }
            }
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
    }
}
