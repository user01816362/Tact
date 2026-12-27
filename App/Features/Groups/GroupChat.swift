import SwiftUI

struct GroupChat: View {
    @Environment(Workspace.self) private var workspace
    let id: UUID
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var taskID: UUID?
    @State private var detail: RoomMessage?

    var body: some View {
        if let room = workspace.data.rooms?.first(where: { $0.id == id }) {
            let lookup = Dictionary(room.messages.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            ScrollViewReader { reader in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 22) {
                        ForEach(room.messages) { message in
                            GroupMessageRow(
                                agent: message.author.flatMap { author in workspace.data.agents.first { $0.id == author } },
                                message: message,
                                parent: message.parent.flatMap { lookup[$0] },
                                onReply: { workspace.groupDrafts[id, default: GroupDraft()].replyingTo = message.id },
                                onRetry: {
                                    workspace.discuss(
                                        roomID: id,
                                        text: "",
                                        target: message.author,
                                        replyingTo: message.parent,
                                        retry: message.id,
                                        rounds: 1
                                    )
                                },
                                canRetry: workspace.running == nil,
                                onDetails: { detail = message },
                                onOpenTask: { taskID = message.task },
                                onOpenParent: { parentID in
                                    withAnimation(reduceMotion ? nil : .snappy) { reader.scrollTo(parentID, anchor: .center) }
                                }
                            )
                            .id(message.id)
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 18)
                    .tactContentWidth(880)
                }
                .transcriptScroll()
                .scrollDismissesKeyboard(.interactively)
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    GroupComposer(room: room, draft: Binding(
                        get: { workspace.groupDrafts[id] ?? GroupDraft() },
                        set: { workspace.groupDrafts[id] = $0 }
                    ))
                    .padding(.horizontal, 12)
                    .padding(.top, 8)
                    .padding(.bottom, 6)
                    .background(.background)
                }
            }
            .navigationTitle(room.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarOverflowMenu {
                    Button("Provider and model", systemImage: "cpu") {
                        workspace.presentation = .providerSettings
                    }
                }
            }
            .navigationDestination(item: $taskID) { task in
                GroupTaskView(roomID: id, taskID: task, showsGroupLink: false)
            }
            .sheet(item: $detail) { message in
                GroupMessageDetailsView(roomID: id, message: message)
            }
        } else {
            ContentUnavailableView("Group unavailable", systemImage: "person.3")
        }
    }
}
