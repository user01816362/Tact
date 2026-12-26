import SwiftUI

struct ChatView: View {
    @Environment(Workspace.self) private var workspace
    @State private var showingHistory = false

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 28) {
                    if workspace.chat?.turns.isEmpty ?? true {
                        NewChatWelcome()
                            .padding(.top, 44)
                    }

                    ForEach(workspace.chat?.turns ?? []) { turn in
                        ConversationTurnView(
                            turn: turn,
                            onEdit: { workspace.branch(turn, retry: false) },
                            onRetry: { workspace.branch(turn, retry: true) },
                            canRetry: workspace.running == nil
                        )
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 18)
                .tactContentWidth(880)
            }
            .defaultScrollAnchor(.bottom, for: .sizeChanges)
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                ChatComposer()
                    .padding(.horizontal, 12)
                    .padding(.top, 8)
                    .padding(.bottom, 6)
                    .background(.background)
            }
            .navigationTitle(workspace.chat?.agent.name ?? "New chat")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    ProfileSwitcherButton()
                }
                ToolbarItem(placement: .topBarPinnedTrailing) {
                    Button("New chat", systemImage: "square.and.pencil") {
                        workspace.selected = nil
                        workspace.draft = ""
                    }
                }
                ToolbarOverflowMenu {
                    Button("Conversation history", systemImage: "clock.arrow.circlepath") {
                        showingHistory = true
                    }
                    Button("Provider and model", systemImage: "cpu") {
                        workspace.presentation = .providerSettings
                    }
                }
            }
            .sheet(isPresented: $showingHistory) { HistoryView() }
        }
    }
}

private struct NewChatWelcome: View {
    @Environment(Workspace.self) private var workspace

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("What can we work on?")
                .font(.largeTitle.weight(.semibold))
                .tracking(-0.4)
                .fixedSize(horizontal: false, vertical: true)
            Text("Start a conversation with an agent in this profile.")
                .font(.body)
                .foregroundStyle(.secondary)
            Menu {
                ForEach(workspace.data.agents) { agent in
                    Button(agent.name, systemImage: "bubble.left") {
                        let currentDraft = workspace.draft
                        workspace.start(agent)
                        workspace.draft = currentDraft
                    }
                }
            } label: {
                Label("Choose an agent", systemImage: "person.2")
            }
            .buttonStyle(.bordered)
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }
}

private struct ConversationTurnView: View {
    @Environment(Workspace.self) private var workspace
    let turn: Turn
    let onEdit: () -> Void
    let onRetry: () -> Void
    let canRetry: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            PromptMessageView(prompt: turn.prompt, onEdit: onEdit, onRetry: onRetry, canRetry: canRetry)

            if let events = turn.events, !events.isEmpty {
                ToolActivityDisclosure(events: events)
            }

            if !turn.reply.isEmpty {
                ReplyView(text: turn.reply)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if turn.status != "Completed" {
                TurnProgressView(status: turn.status)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct PromptMessageView: View {
    let prompt: String
    let onEdit: () -> Void
    let onRetry: () -> Void
    let canRetry: Bool

    var body: some View {
        HStack(alignment: .bottom) {
            Spacer(minLength: 44)
            Text(prompt)
                .font(.body)
                .foregroundStyle(.primary)
                .textSelection(.enabled)
                .frame(maxWidth: 680, alignment: .leading)
                .padding(.horizontal, 15)
                .padding(.vertical, 11)
                .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20))
                .contextMenu {
                    Button("Copy message", systemImage: "doc.on.doc") {
                        UIPasteboard.general.string = prompt
                    }
                    Button("Edit in new chat", systemImage: "pencil", action: onEdit)
                    Button("Try again in new chat", systemImage: "arrow.clockwise", action: onRetry)
                        .disabled(!canRetry)
                }
        }
        .frame(maxWidth: .infinity)
    }
}

private struct ToolActivityDisclosure: View {
    let events: [String]

    var body: some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 10) {
                Text(verbatim: events.map { "• " + $0 }.joined(separator: "\n"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
            .padding(.top, 8)
        } label: {
            Label("Tool activity · \(events.count)", systemImage: "wrench.and.screwdriver")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
        }
    }
}

private struct TurnProgressView: View {
    let status: String

    var body: some View {
        HStack(spacing: 9) {
            if status == "Running" {
                ProgressView()
                    .controlSize(.small)
            } else {
                Image(systemName: status == "Completed" ? "checkmark.circle" : "exclamationmark.circle")
                    .foregroundStyle(status == "Failed" ? AnyShapeStyle(.red) : AnyShapeStyle(.secondary))
            }
            Text(status)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }
}

struct HistoryView: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""

    private var matches: [Conversation] {
        workspace.data.chats.filter { chat in
            chat.bot != true && !chat.turns.isEmpty && (search.isEmpty || chat.agent.name.localizedCaseInsensitiveContains(search)
                || chat.turns.contains { $0.prompt.localizedCaseInsensitiveContains(search) || $0.reply.localizedCaseInsensitiveContains(search) })
        }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(matches) { chat in
                    Button {
                        workspace.selected = chat.id
                        workspace.draft = ""
                        dismiss()
                    } label: {
                        HistoryRow(chat: chat)
                    }
                    .buttonStyle(.plain)
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        if workspace.running != chat.id {
                            Button("Delete", systemImage: "trash", role: .destructive) {
                                workspace.data.chats.removeAll { $0.id == chat.id }
                                workspace.save()
                            }
                        }
                    }
                }
                if matches.isEmpty {
                    ContentUnavailableView.search(text: search)
                        .listRowBackground(Color.clear)
                }
            }
            .listStyle(.insetGrouped)
            .searchable(text: $search, prompt: "Search conversations")
            .navigationTitle("History")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

private struct HistoryRow: View {
    let chat: Conversation

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(chat.title)
                .font(.headline)
                .lineLimit(2)
            HStack(spacing: 6) {
                Text(chat.agent.name)
                Text("·")
                Text(chat.turns.last?.date ?? .now, style: .relative)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(.vertical, 3)
    }
}
