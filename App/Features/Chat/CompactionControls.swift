import SwiftUI

struct CompactionControls: View {
    @Environment(Workspace.self) private var workspace
    let chat: Conversation
    let limit: Int?
    @State private var draft: Double?

    var body: some View {
        Toggle("Compact automatically", isOn: Binding(
            get: { chat.autoCompact == true },
            set: { workspace.setCompaction(chat.id, automatic: $0) }
        ))
        .disabled(limit == nil && chat.autoCompact != true)

        if chat.autoCompact == true, let limit {
            let percent = draft ?? Double(chat.threshold)
            let range = Conversation.thresholdRange
            let display = (percent / 100).formatted(.percent.precision(.fractionLength(0)))
            VStack(alignment: .leading) {
                LabeledContent("Compact at", value: display)
                Slider(value: Binding(get: { draft ?? Double(chat.threshold) }, set: { draft = $0 }),
                       in: Double(range.lowerBound)...Double(range.upperBound), step: 1) {
                    Text("Compact at")
                } onEditingChanged: { editing in
                    if !editing, let draft {
                        workspace.setCompaction(chat.id, percent: Int(draft.rounded()))
                        self.draft = nil
                    }
                }
                .accessibilityValue(display)
                LabeledContent("Token threshold", value: Conversation.trigger(limit: limit, percent: Int(percent)).formatted())
                    .font(.caption).foregroundStyle(.secondary)
            }
        } else if limit == nil {
            Text("Automatic compaction needs a model limit from the provider.")
                .font(.footnote).foregroundStyle(.secondary)
        }
    }
}
