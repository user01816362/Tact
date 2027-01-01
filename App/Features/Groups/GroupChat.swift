import SwiftUI

struct GroupChat: View {
    @Environment(Workspace.self) private var workspace
    let id: UUID
    var focus: UUID? = nil
    @State private var spaceRoom: BotRoom?
    @State private var assigning = false
    @State private var sharedTools = false
    @State private var exporting = false
    @State private var inbox = false
    @State private var editing = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var positions = GroupPositions()
    @State private var taskID: UUID?
    @State private var detail: RoomMessage?

    var body: some View {
        if let room = workspace.data.rooms?.first(where: { $0.id == id }) {
            let lookup = positions.index(for: room.messages)
            ScrollViewReader { reader in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 22) {
                        if room.messages.isEmpty {
                            let members = workspace.data.members(of: room)
                            VStack(spacing: 10) {
                                GroupMark(members: members)
                                Text(members.map(\.name).joined(separator: ", ")).font(.headline)
                                Text("Everyone available replies in order. Start with @ to ask specific members.")
                                    .font(.subheadline).foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                            .multilineTextAlignment(.center)
                            .padding(.vertical, 24)
                        }
                        ForEach(room.messages) { message in
                            GroupMessageRow(
                                agent: message.author.flatMap { author in workspace.data.bot(author)?.identity },
                                roomID: id, message: message,
                                lastInTask: lookup.latest[message.task] == message.id,
                                parent: message.quoted == true || message.retryOf != nil
                                    ? message.parent.flatMap { lookup.offsets[$0] }.map { room.messages[$0] } : nil,
                                onReply: { reply(to: message) },
                                onRetry: {
                                    workspace.discuss(
                                        roomID: id,
                                        text: "",
                                        targets: [message.author].compactMap { $0 },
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
                            .swipeActions(edge: .leading) {
                                Button("Reply", systemImage: "arrowshape.turn.up.left") { reply(to: message) }
                            }
                            .id(message.id)
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 18)
                    .tactContentWidth(880)
                }
                .swipeActionsContainer()
                .transcriptScroll()
                .openMessage(focus, using: reader)
                .scrollDismissesKeyboard(.interactively)
                .chatComposer {
                    GroupComposer(room: room, sharedTools: sharedTools, draft: Binding(
                        get: { workspace.groupDrafts[id] ?? GroupDraft() },
                        set: { workspace.groupDrafts[id] = $0 }
                    ))
                }
            }
            .navigationTitle(room.name)
            .navigationBarTitleDisplayMode(.inline)
            .chatTabVisibility()
            .toolbar {
                WorkToolbar()
                ToolbarItem(placement: .principal) {
                    Button { editing = true } label: {
                        VStack(spacing: 1) {
                            Text(room.name).font(.headline).lineLimit(1)
                            HStack(spacing: 4) {
                                Text("\(room.members.count) members")
                                Image(systemName: "chevron.down").imageScale(.small)
                            }
                            .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Edit group and members")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    let pending = room.deliveries?.contains(where: \.pending) == true
                    Button("Group inbox", systemImage: pending ? "tray.full.fill" : "tray") { inbox = true }
                }
                ToolbarOverflowMenu {
                    Button("Peer review", systemImage: "checklist") { assigning = true }
                        .disabled(workspace.running != nil || room.members.count < 2)
                    Toggle("Shared tools", isOn: $sharedTools)
                    Button("Shared space", systemImage: "square.and.pencil") { spaceRoom = room }
                    Button("Share messages", systemImage: "square.and.arrow.up") { exporting = true }
                    Button("Edit group", systemImage: "person.2") { editing = true }
                    Button(room.pinned == true ? String(localized: "Unpin") : String(localized: "Pin"), systemImage: room.pinned == true ? "pin.slash" : "pin") {
                        workspace.togglePin(room)
                    }
                    Button("Provider and model", systemImage: "cpu") {
                        workspace.presentation = .providerSettings
                    }
                }
            }
            .navigationDestination(item: $taskID) { task in
                GroupTaskView(roomID: id, taskID: task, showsGroupLink: false)
            }
            .navigationDestination(isPresented: $inbox) { GroupInbox(id: id) }
            .sheet(isPresented: $assigning) { TeamAssignment(room: room) }
            .sheet(item: $spaceRoom) { SharedSpaceEditor(room: $0) }
            .sheet(isPresented: $exporting) {
                NavigationStack { GroupExport(room: room) }
            }
            .sheet(isPresented: $editing) {
                GroupPicker(setup: GroupSetup(room: room)) { _ in }
            }
            .sheet(item: $detail) { message in
                GroupMessageDetailsView(roomID: id, message: message)
            }
        } else {
            ContentUnavailableView("Group unavailable", systemImage: "person.3")
        }
    }

    private func reply(to message: RoomMessage) {
        var draft = workspace.groupDrafts[id] ?? GroupDraft()
        if message.delivery != nil, draft.targets.isEmpty, draft.text.isEmpty,
           let leader = workspace.data.rooms?.first(where: { $0.id == id })?.leader {
            draft.targets = [leader]
        }
        draft.replyingTo = message.id
        workspace.groupDrafts[id] = draft
    }
}

// Retain only structural keys. Each rendering reads current message values,
// including edits, progress, acceptance and new fragments, from the room.
private final class GroupPositions {
    struct Index {
        var offsets: [UUID: Int] = [:]
        var latest: [UUID: UUID] = [:]
    }

    private var keys: [(id: UUID, task: UUID)] = []
    private var cached = Index()

    func index(for messages: [RoomMessage]) -> Index {
        if keys.count == messages.count && messages.indices.allSatisfy({ i in
            keys[i].id == messages[i].id && keys[i].task == messages[i].task
        }) { return cached }

        keys.removeAll(keepingCapacity: true)
        cached = Index()
        for (offset, message) in messages.enumerated() {
            keys.append((message.id, message.task))
            cached.offsets[message.id] = offset
            cached.latest[message.task] = message.id
        }
        return cached
    }
}
