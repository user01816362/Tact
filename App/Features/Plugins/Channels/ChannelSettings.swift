import SwiftUI

struct ChannelSettings: View {
    @Environment(Workspace.self) private var workspace
    let agent: Agent
    @State private var token = ""
    @State private var chat = ""
    @State private var groupID = ""
    @State private var documents = false

    var body: some View {
        let session = workspace.channels[agent.id]
        let active = session?.active == true
        Form {
            if let session, active {
                Section("Connected account") {
                    if let account = session.account {
                        Text(verbatim: account.handles.first.map { "@" + $0 } ?? String(account.id))
                    }
                    LabeledContent("Allowed sender", value: String(session.owner))
                    if let group = session.group { LabeledContent("Group", value: String(group)) }
                    if let notice = session.retry ?? (session.status == "Working" ? workspace.retry : nil) {
                        RetryStatus(notice: notice)
                    } else { Text(DisplayText.label(session.status)) }
                    Button("Disconnect", role: .destructive) { session.stop() }
                }
            } else {
                Section("Channel credentials") {
                    SecureField("Bot token", text: $token)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .textContentType(.password)
                    TextField("Allowed sender ID", text: $chat).keyboardType(.numberPad)
                    TextField("Optional group ID", text: $groupID).keyboardType(.numbersAndPunctuation)
                    Toggle("Include text documents", isOn: $documents)
                }
                Section {
                    Button("Connect while Tact is open") {
                        guard let owner = Int64(chat) else { return }
                        let connection = ChannelSession(owner: owner, group: Int64(groupID), documents: documents)
                        workspace.channels[agent.id] = connection
                        connection.start(workspace: workspace, agent: agent, token: token)
                        token = ""
                    }
                    .disabled(token.isEmpty || (Int64(chat) ?? 0) <= 0 ||
                              (!groupID.isEmpty && (Int64(groupID) ?? 0) >= 0) ||
                              workspace.data.bot(agent.id)?.paused == true)
                    if let status = session?.status, !status.isEmpty { Text(DisplayText.label(status)).foregroundStyle(.secondary) }
                } footer: {
                    Text("Use a dedicated account. Leave the group blank for private messages. In a group use /tact, a leading @mention or a reply. A document needs a caption and must be UTF-8 text up to 64 KB.")
                }
            }
            Section {
                Text("The channel shares \(agent.name)’s files, memory and tool permissions. The allowed sender can trigger model requests. Group replies are public to that group.")
                Text("Listening continues across tabs and profiles. iOS can suspend it in the background. The token stays in memory until disconnection.")
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
        .navigationTitle("Messaging channel")
        .navigationBarTitleDisplayMode(.inline)
    }
}
