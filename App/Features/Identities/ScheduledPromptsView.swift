import SwiftUI

struct ScheduledPromptsView: View {
    @Environment(Workspace.self) private var workspace
    let owner: Identity
    @State private var text = ""
    @State private var date = Date.now.addingTimeInterval(3600)

    var body: some View {
        let provider = workspace.data.provider(for: owner.id)
        Form {
            Section {
                TextField("Message", text: $text, axis: .vertical).lineLimit(2...8)
                DatePicker("Send at", selection: $date, in: Date.now...)
                Text(verbatim: provider.displayName + " · " + provider.model)
                Button("Schedule message") {
                    if workspace.schedule(text, for: owner, at: date) { text = "" }
                }
                .disabled(provider.model.isEmpty || text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                          text.utf8.count > 8192 || date <= Date.now || workspace.data.bot(owner.id)?.paused == true)
            } footer: {
                Text("Sends once in a new chat without tools. Keep this profile open in the foreground and close Settings. After five minutes the message expires. Provider charges may apply.")
            }
            Section("Scheduled messages") {
                ForEach((workspace.data.schedules ?? []).filter { $0.owner == owner.id }.sorted { $0.date < $1.date }) { item in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(verbatim: item.prompt).textSelection(.enabled)
                        Text(item.date, format: .dateTime).foregroundStyle(.secondary)
                        if item.blocked { Text("Check the model, login and identity before scheduling again.") }
                        else if item.date.timeIntervalSinceNow <= -300 { Text("Expired") }
                        Button("Remove", role: .destructive) { workspace.cancelSchedule(item.id) }
                            .buttonStyle(.borderless)
                    }
                }
            }
        }
        .navigationTitle("Scheduled messages")
    }
}
