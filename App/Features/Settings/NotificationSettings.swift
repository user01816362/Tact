import SwiftUI
import UserNotifications

struct NotificationSettings: View {
    @Environment(Workspace.self) private var workspace
    @State private var notice = ""
    @State private var requesting = false

    var body: some View {
        Form { preferences }
            .navigationTitle("Notifications")
    }

    private var preferences: some View {
        Section {
            Toggle("Task results and approvals", isOn: Binding(
                get: { workspace.data.notifications == true },
                set: { value in
                    notice = ""
                    requesting = true
                    Task {
                        defer { requesting = false }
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
            .disabled(requesting)
            if !notice.isEmpty {
                Label(DisplayText.label(notice), systemImage: "info.circle")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("Notifications")
        } footer: {
            Text("The Lock Screen can show the profile name and task status.")
        }
    }
}
