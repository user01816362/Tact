import SwiftUI

struct ComposerModelBar: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var picking = false
    let agent: Agent
    let conversationID: UUID?
    let showContext: () -> Void

    var body: some View {
        let provider = workspace.data.provider(for: agent.id)
        let chat = workspace.data.chats.first { $0.id == conversationID }
        let automatic = agent.access == .automatic && !agent.permittedTools.isEmpty && provider.selectedModel?.allowsTools != false
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(spacing: 6))
        layout {
            Button {
                if workspace.data.connections.isEmpty { workspace.presentation = .providerSettings }
                else { picking = true }
            } label: {
                HStack(spacing: 5) {
                    Text(verbatim: provider.model.isEmpty ? String(localized: "Choose model") : provider.model)
                        .lineLimit(typeSize.isAccessibilitySize ? 2 : 1).truncationMode(.middle)
                    Image(systemName: "chevron.down").font(.caption2)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .foregroundStyle(.primary)
            .layoutPriority(1)
            .popover(isPresented: $picking) {
                QuickModelPicker(agentID: agent.id, current: provider)
            }
            .disabled(workspace.running != nil || conversationID.flatMap { workspace.parallelReplies[$0] } != nil)
            HStack(spacing: 2) {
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
                        let level = DisplayText.label(provider.effort?.capitalized ?? "Default")
                        ViewThatFits(in: .horizontal) {
                            Label(level, systemImage: "brain").fixedSize()
                            Image(systemName: "brain").accessibilityLabel(level)
                        }
                        .frame(minWidth: 44, minHeight: 44)
                    }
                    .accessibilityHint("Reasoning effort")
                    .disabled(workspace.running != nil || conversationID.flatMap { workspace.parallelReplies[$0] } != nil)
                }
                Spacer(minLength: 0)
                if let page = workspace.pages[agent.id] {
                    NavigationLink {
                        WatchedPage(session: page, name: agent.name)
                    } label: {
                        Image(systemName: "safari").frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("View active page")
                }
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
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        .font(.subheadline.weight(.medium))
        .padding(.leading, 20)
        .padding(.trailing, 12)
    }
}
