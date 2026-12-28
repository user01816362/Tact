import SwiftUI

struct ConversationTurnView: View {
    @Environment(Workspace.self) private var workspace
    @State private var details = false
    let agent: Agent
    let turn: Turn
    let onEdit: () -> Void
    let onRetry: () -> Void
    let canRetry: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if let ids = turn.imageIDs {
                HStack {
                    Spacer()
                    ForEach(ids, id: \.self) { id in
                        SentPhoto(url: workspace.attachments.appending(path: id.uuidString + ".jpg"))
                    }
                }
            }
            if !turn.prompt.isEmpty {
                PromptMessageView(prompt: turn.prompt, onEdit: onEdit, onRetry: onRetry, canRetry: canRetry)
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Text(agent.name).font(.subheadline.weight(.semibold))
                    Spacer(minLength: 4)
                    if turn.status != "Running" {
                        Menu {
                            Button("Message details", systemImage: "info.circle") { details = true }
                            Button("Edit in new chat", systemImage: "pencil", action: onEdit)
                            Button("Try again in new chat", systemImage: "arrow.clockwise", action: onRetry)
                                .disabled(!canRetry)
                        } label: {
                            HStack(spacing: 4) {
                                if let usage = turn.usage {
                                    Text(usage.total, format: .number).font(.caption.monospacedDigit())
                                }
                                Image(systemName: "ellipsis.circle")
                            }
                            .frame(minWidth: 44, minHeight: 44)
                            .foregroundStyle(.secondary)
                        }
                        .accessibilityLabel("Message details")
                    }
                    if turn.status != "Running", !turn.reply.isEmpty {
                        CopyTextButton(value: turn.reply, title: "Copy response")
                            .labelStyle(.iconOnly).foregroundStyle(.secondary)
                    }
                }
                TurnResponse(turn: turn)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .sheet(isPresented: $details) { TurnDetails(turn: turn).presentationDetents([.medium, .large]) }
    }
}

struct TurnResponse: View {
    let turn: Turn

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let steps = turn.steps, !steps.isEmpty {
                ToolActivityDisclosure(steps: steps)
            } else if let events = turn.events, !events.isEmpty {
                DisclosureGroup("Tool activity") {
                    Text(verbatim: events.joined(separator: "\n")).font(.subheadline).textSelection(.enabled)
                }
            }

            if !turn.reply.isEmpty {
                ReplyView(text: turn.reply)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if turn.status != "Completed" && turn.steps?.last?.state.active != true {
                TurnProgressView(turn: turn)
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
            Spacer(minLength: 24)
            Text(prompt)
                .font(.body)
                .foregroundStyle(.primary)
                .textSelection(.enabled)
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

private struct SentPhoto: View {
    let url: URL
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image { Image(uiImage: image).resizable().scaledToFill() }
            else { Image(systemName: "photo") }
        }
        .frame(width: 80, height: 80)
        .clipShape(.rect(cornerRadius: 14))
        .accessibilityLabel("Photo")
        .task(id: url) {
            image = await UIImage(contentsOfFile: url.path)?.byPreparingThumbnail(ofSize: CGSize(width: 240, height: 240))
        }
    }
}
