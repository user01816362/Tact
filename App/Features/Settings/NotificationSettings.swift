import SwiftUI
import UserNotifications

struct NotificationSettings: View {
    @Environment(Workspace.self) private var workspace
    @AppStorage(ActivityCounts.scopeKey) private var allProfiles = false
    @State private var notice = ""
    @State private var requesting = false

    var body: some View {
        Form {
            preferences
            Section {
                Toggle("Include all profiles in the widget", isOn: $allProfiles)
            } footer: {
                Text("Applies on this device. The widget shares counts and update times only.")
            }
            Section {
                Toggle("Live Activities", isOn: preference(\.liveActivities, default: false))
            } footer: {
                Text("Show private task status on the Lock Screen, including parallel replies. Prompts and replies stay hidden.")
            }
            if workspace.data.notifications == true {
                Section("Notify me about") {
                    Toggle("Scheduled reminders", isOn: preference(\.scheduleAlerts, default: false))
                    Toggle("Group inbox", isOn: preference(\.inboxAlerts, default: false))
                    Toggle("Approvals", isOn: preference(\.approvalAlerts))
                    Toggle("Completed tasks", isOn: preference(\.resultAlerts))
                    Toggle("Failures and interruptions", isOn: preference(\.failureAlerts))
                }
                Section("Presentation") {
                    Toggle("Sound", isOn: preference(\.alertSound))
                    Toggle("Show while Tact is open", isOn: preference(\.foregroundAlerts, default: false))
                    Toggle("Hide profile name", isOn: preference(\.privateAlerts, default: false))
                }
            }
        }
        .navigationTitle("Notifications")
    }

    private func preference(_ path: WritableKeyPath<Archive, Bool?>, default fallback: Bool = true) -> Binding<Bool> {
        Binding(get: { workspace.data[keyPath: path] ?? fallback }, set: { value in
            let previous = workspace.data[keyPath: path]
            workspace.data[keyPath: path] = value
            if !workspace.save() { workspace.data[keyPath: path] = previous }
            else { workspace.refreshReminders() }
        })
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
                        let previous = workspace.data.notifications
                        if value {
                            let granted = try? await UNUserNotificationCenter.current()
                                .requestAuthorization(options: [.alert, .sound])
                            workspace.data.notifications = granted == true
                            if granted != true { notice = "Allow notifications in iOS Settings." }
                        } else {
                            workspace.data.notifications = false
                        }
                        if !workspace.save() { workspace.data.notifications = previous }
                        else { workspace.refreshReminders() }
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
