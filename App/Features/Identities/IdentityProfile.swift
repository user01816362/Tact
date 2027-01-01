import SwiftUI

struct IdentityProfile: View {
    @Environment(Workspace.self) private var workspace
    let owner: Identity

    var body: some View {
        if let agent = owner.resolve(in: workspace.data) {
            let model = workspace.data.provider(for: owner.id)
            List {
                Section {
                    NavigationLink {
                        ProfileFieldEditor(owner: owner, item: agent, instructions: false)
                    } label: {
                        HStack(spacing: 14) {
                            AgentMark(agent: agent, size: 52)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(verbatim: agent.name).font(.headline)
                                if let role = agent.role, !role.isEmpty {
                                    Text(verbatim: role).font(.subheadline).foregroundStyle(.secondary)
                                } else {
                                    Text("Name and appearance").font(.subheadline).foregroundStyle(.secondary)
                                }
                            }
                        }
                        .padding(.vertical, 6)
                    }
                    NavigationLink {
                        ProfileFieldEditor(owner: owner, item: agent, instructions: true)
                    } label: {
                        Label("Instructions", systemImage: "text.alignleft")
                    }
                    NavigationLink {
                        ModelPicker(agentID: owner.id)
                    } label: {
                        LabeledContent("Model", value: model.model.isEmpty ? String(localized: "Choose model") : model.model)
                    }
                    NavigationLink {
                        ToolAccessView(owner: owner)
                    } label: {
                        LabeledContent("Tool access", value: DisplayText.label((agent.access ?? .off).rawValue))
                    }
                }
                Section {
                    NavigationLink {
                        IdentitySessions(owner: owner)
                    } label: {
                        Label("Chats and usage", systemImage: "clock.arrow.circlepath")
                    }
                    NavigationLink {
                        ReplyUsageView(owner: owner)
                    } label: {
                        Label("Reply usage", systemImage: "chart.bar")
                    }
                    NavigationLink("Run limits") { RunBudgetView(owner: owner) }
                    NavigationLink {
                        ScheduledPromptsView(owner: owner)
                    } label: {
                        Label("Scheduled messages", systemImage: "calendar.badge.clock")
                    }
                    if owner.isBot, let login = workspace.ssh[owner.id], case .host = login.shell {
                        NavigationLink { HostJobs(owner: owner, login: login).id(login.id) } label: {
                            Label("Deployments", systemImage: "server.rack")
                        }
                    }
                    NavigationLink {
                        SSHConsole(owner: owner)
                    } label: {
                        Label("SSH console", systemImage: "terminal")
                    }
                    NavigationLink {
                        SkillLibraryView(owner: owner.id)
                    } label: {
                        LabeledContent("Skills", value: workspace.skills(for: owner.id).filter(\.enabled).count.formatted())
                    }
                    NavigationLink {
                        PluginsView(id: owner.id)
                    } label: {
                        Label("Plugins", systemImage: "puzzlepiece.extension")
                    }
                }
                WorkspaceStorageSection(owner: owner)
                if owner.isBot, let bot = workspace.data.bot(owner.id) {
                    let memberships = (workspace.data.rooms ?? []).filter { $0.members.contains(bot.id) }
                    if !memberships.isEmpty {
                        Section("Groups") {
                            ForEach(memberships) { room in
                                Button {
                                    workspace.presentation = nil
                                    workspace.botPath = [.group(room.id)]
                                    workspace.tab = .bots
                                } label: {
                                    LabeledContent {
                                        if room.leader == bot.id { Text("Group leader") }
                                        else { Text("Group member") }
                                    } label: {
                                        Text(verbatim: room.name)
                                    }
                                }
                            }
                        }
                    }
                    Section {
                        Button(bot.paused ? String(localized: "Resume bot") : String(localized: "Pause bot"),
                               systemImage: bot.paused ? "play" : "pause") {
                            var next = bot
                            next.paused.toggle()
                            workspace.saveBot(next)
                        }
                    } footer: {
                        Text("Pausing stops current work involving this bot. Its chats, memory and files stay on this device.")
                    }
                }
                Section {
                    Text(verbatim: owner.id.uuidString).font(.footnote.monospaced()).textSelection(.enabled)
                } header: {
                    Text(owner.isBot ? String(localized: "Bot ID") : String(localized: "Agent ID"))
                }
            }
            .navigationTitle(owner.isBot ? String(localized: "Bot settings") : String(localized: "Agent profile"))
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
