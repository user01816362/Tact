import SwiftUI

struct ScheduledPromptsView: View {
    @Environment(Workspace.self) private var workspace
    let owner: Identity
    @State private var frequency = ScheduledPrompt.Frequency.once
    @State private var background = false
    @State private var editing: UUID?
    @State private var text = ""
    @State private var date = Date.now.addingTimeInterval(3600)

    var body: some View {
        let provider = workspace.data.provider(for: owner.id)
        Form {
            Section {
                TextField("Message", text: $text, axis: .vertical).lineLimit(2...8)
                DatePicker("Send at", selection: $date, in: Date.now...)
                Text(verbatim: provider.displayName + " · " + provider.model)
                Picker("Repeat", selection: $frequency) {
                    Text("Once").tag(ScheduledPrompt.Frequency.once)
                    Text("Daily").tag(ScheduledPrompt.Frequency.daily)
                    Text("Weekly").tag(ScheduledPrompt.Frequency.weekly)
                }
                Toggle("Allow background refresh", isOn: $background)
                Button(editing == nil ? String(localized: "Schedule message") : String(localized: "Reschedule")) {
                    if workspace.schedule(text, for: owner, at: date, frequency: frequency, background: background, replacing: editing) {
                        background = false
                        editing = nil
                        frequency = .once
                        text = ""
                    }
                }
                .disabled(provider.model.isEmpty || text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                          text.utf8.count > 8192 || date <= Date.now || workspace.data.bot(owner.id)?.paused == true)
                if editing != nil {
                    Button("Cancel", role: .cancel) { background = false; editing = nil; text = ""; frequency = .once }
                }
            } footer: {
                if background {
                    Text("Runs even when you switch profiles.")
                    Text("iOS chooses when to run. Delivery may be up to an hour late and requires an unlocked device. Tools stay off. Provider charges may apply.")
                } else {
                    Text("Each occurrence starts a chat without tools. Keep this profile open and close Settings. Missed occurrences expire after five minutes. Repeats skip missed runs. Provider charges may apply.")
                }
            }
            Section("Scheduled messages") {
                ForEach((workspace.data.schedules ?? []).filter { $0.owner == owner.id }.sorted { $0.date < $1.date }) { item in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(verbatim: item.prompt).textSelection(.enabled)
                        Text(item.date, format: .dateTime).foregroundStyle(.secondary)
                        if item.blocked { Text("Check the model, login and identity before scheduling again.") }
                        else if item.date.timeIntervalSinceNow <= -item.window { Text("Expired") }
                        if item.background == true { Label("Background refresh", systemImage: "clock.arrow.circlepath") }
                        if item.frequency == .daily { Text("Daily") }
                        if item.frequency == .weekly { Text("Weekly") }
                        Button("Reschedule") {
                            editing = item.id
                            background = item.background == true
                            text = item.prompt
                            frequency = item.frequency ?? .once
                            date = max(item.date, Date.now.addingTimeInterval(3600))
                        }
                        .buttonStyle(.borderless)
                        Button("Remove", role: .destructive) {
                            if editing == item.id { editing = nil; text = ""; frequency = .once }
                            workspace.cancelSchedule(item.id)
                        }
                            .buttonStyle(.borderless)
                    }
                }
            }
        }
        .navigationTitle("Scheduled messages")
    }
}
