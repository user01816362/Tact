import SwiftUI

struct ComposerModelBar: View {
    @Environment(Workspace.self) private var workspace
    let agent: Agent
    let conversationID: UUID?
    let showContext: () -> Void

    var body: some View {
        let provider = workspace.data.provider(for: agent.id)
        let chat = workspace.data.chats.first { $0.id == conversationID }
        let automatic = agent.access == .automatic && !agent.permittedTools.isEmpty && provider.selectedModel?.allowsTools != false
        HStack(spacing: 8) {
            Button {
                workspace.presentation = provider.model.isEmpty ? .providerSettings : .modelPicker(agent.id)
            } label: {
                HStack(spacing: 5) {
                    Text(verbatim: provider.model.isEmpty ? String(localized: "Choose model") : provider.model)
                        .lineLimit(1).truncationMode(.middle)
                    Image(systemName: "chevron.down").font(.caption2)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .disabled(workspace.running != nil)
            if !provider.availableEfforts.isEmpty {
                Menu {
                    Picker("Reasoning effort", selection: Binding(
                        get: { provider.effort },
                        set: { effort in
                            var next = provider
                            next.effort = effort
                            workspace.selectModel(next, for: agent.id)
                        })) {
                        Text("Provider default").tag(nil as String?)
                        ForEach(provider.availableEfforts, id: \.self) { level in
                            Text(DisplayText.label(level.capitalized)).tag(Optional(level))
                        }
                    }
                } label: {
                    Label(DisplayText.label(provider.effort?.capitalized ?? "Default"), systemImage: "brain")
                        .lineLimit(1).frame(minWidth: 44, minHeight: 44)
                }
                .accessibilityHint("Reasoning effort")
                .disabled(workspace.running != nil)
            }
            Spacer(minLength: 0)
            Button { workspace.presentation = .plugins(agent.id) } label: {
                Image(systemName: automatic ? "bolt.fill" : "puzzlepiece.extension")
                    .foregroundStyle(automatic ? Color.orange : Color.secondary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(automatic ? Text("YOLO · tools") : Text("Plugins"))
            Button(action: showContext) {
                if let conversationID, workspace.compacting == conversationID {
                    ProgressView()
                } else if let count = chat?.lastContext(for: provider), let limit = provider.contextLimit {
                    Gauge(value: min(1, Double(count) / Double(limit))) { Text("Context window") }
                        .gaugeStyle(.accessoryCircularCapacity)
                } else {
                    Image(systemName: "chart.pie")
                }
            }
            .frame(width: 44, height: 44)
            .accessibilityLabel("Context and usage")
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        .font(.subheadline.weight(.medium))
        .padding(.leading, 20)
        .padding(.trailing, 12)
    }
}
