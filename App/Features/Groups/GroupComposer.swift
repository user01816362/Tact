import SwiftUI

struct GroupComposer: View {
    @State private var voice = InlineDictation()
    @Environment(Workspace.self) private var workspace
    @Environment(\.dynamicTypeSize) private var typeSize
    let room: BotRoom
    let sharedTools: Bool
    @Binding var draft: GroupDraft
    @State private var choosing = false

    private var text: String { draft.text.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        let result = Result { try workspace.data.groupSpeakers(room, text: text, targets: draft.targets) }
        VStack(spacing: 4) {
            if let id = draft.replyingTo, let message = room.messages.first(where: { $0.id == id }) {
                HStack {
                    Label("\(message.displaySpeaker) · \(message.body)", systemImage: "arrowshape.turn.up.left")
                        .lineLimit(2)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Cancel reply", systemImage: "xmark") { draft.replyingTo = nil }
                        .labelStyle(.iconOnly)
                        .frame(minWidth: 44, minHeight: 44)
                }
                .padding(.horizontal)
            }
            let suggestions = voice.active ? [] : self.suggestions
            if !suggestions.isEmpty {
                ScrollView(.horizontal) {
                    HStack {
                        ForEach(suggestions) { member in
                            Button(member.name) { draft.text = "@\(member.name) " }
                                .buttonStyle(.glass)
                        }
                    }
                    .padding(.horizontal)
                }
                .scrollIndicators(.hidden)
            }
            switch result {
            case .success(let speakers):
                if !voice.active && (!text.isEmpty || !draft.targets.isEmpty || draft.rounds > 1) {
                    let count = speakers.count * GroupRecipients.rounds(draft.rounds, count: speakers.count)
                    let names = speakers.map(\.name).joined(separator: ", ")
                    Button { choosing = true } label: {
                        HStack {
                            Text("To \(names)").lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                            Spacer()
                            Text("\(count) replies")
                        }
                        .font(.subheadline)
                        .padding(.horizontal)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            case .failure(let error):
                if suggestions.isEmpty {
                    Text(DisplayText.label(error.localizedDescription))
                        .font(.subheadline).foregroundStyle(.secondary).padding(.horizontal)
                }
            }
            MessageBar(prompt: "Message or @mention", text: $draft.text, conversationID: room.id,
                       valid: (try? result.get()) != nil, voice: voice, send: send) { _ in
                Button("Choose who replies", systemImage: draft.targets.isEmpty ? "person.2" : "person.2.fill") {
                    choosing = true
                }
            }
        }
        .tactContentWidth(880)
        .sheet(isPresented: $choosing) {
            ReplySelection(room: room, selection: draft) { targets, rounds in
                draft.targets = targets
                draft.rounds = rounds
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
    }

    private var suggestions: [Agent] {
        guard text.first == "@", draft.targets.isEmpty, !draft.text.hasSuffix(" ") else { return [] }
        let prefix = String(text.dropFirst()).lowercased()
        return workspace.data.members(of: room).filter {
            workspace.data.bot($0.id)?.paused != true && $0.name.lowercased().hasPrefix(prefix)
        }
    }

    private func send() {
        guard workspace.running == nil, !text.isEmpty else { return }
        workspace.discuss(roomID: room.id, text: text, targets: draft.targets,
                          replyingTo: draft.replyingTo, retry: nil, rounds: draft.rounds, tools: sharedTools)
        if workspace.running == room.id {
            draft.text = ""
            draft.replyingTo = nil
        }
    }
}
