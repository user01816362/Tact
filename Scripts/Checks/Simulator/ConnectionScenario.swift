import Foundation

@MainActor
enum ConnectionScenario {
    static func checkPluginIsolation() throws {
        let workspace = Workspace(profile: UUID())
        let owner = workspace.chatAgent.id
        let tool = PluginServer.Tool(id: UUID(), name: "test", summary: "Read example", schema: "{}")
        var draft = ServerDraft()
        draft.endpoint = "https://fixture.invalid/mcp"
        draft.name = "Example"
        draft.token = "local-plugin-fixture"
        draft.apply(.init(tools: [tool], skipped: 0))
        precondition(!draft.canSave)
        draft.selected.insert(tool.id)
        try workspace.savePlugin(for: owner, draft: draft)
        let restored = Workspace(profile: workspace.profile)
        guard let server = restored.pluginOwner(owner)?.pluginServers?.first else { fatalError("Missing plugin") }
        let credential = PluginCredential(profile: workspace.profile, owner: owner, server: server)
        let stored = try credential.read()
        precondition(stored == draft.token)
        let archive = try JSONEncoder().encode(restored.data)
        precondition(archive.range(of: Data(draft.token.utf8)) == nil)
        precondition((try? PluginCredential(profile: workspace.profile, owner: UUID(), server: server).read()) == nil)
        precondition((try? PluginCredential(profile: UUID(), owner: owner, server: server).read()) == nil)
        try restored.removePlugin(for: owner, server: server)
        precondition((try? credential.read()) == nil)
    }

    static func checkCustomProvider() async throws {
        let workspace = Workspace(profile: UUID())
        let owner = workspace.chatAgent.id
        var provider = Provider(namespace: workspace.profile, endpoint: "https://fixture.invalid/custom/v1/chat/completions")
        let options = try await provider.models(token: "test")
        precondition(options.map(\.id) == ["custom"])
        provider.select(options[0])
        provider.name = "Example"
        try workspace.saveConnection(provider, token: "test", replacing: nil)
        defer { try? provider.save("") }
        var choice = provider
        choice.select(ModelInfo(id: choice.model, contextLimit: 100))
        precondition(workspace.selectModel(choice, for: owner))
        let photo = ImageAttachment(jpeg: Data([1, 2, 3]))
        workspace.images[owner] = [photo]
        workspace.send()
        await workspace.task?.value
        guard let chat = workspace.chat, let first = chat.turns.first else { fatalError("Lost photo") }
        precondition(first.imageIDs == [photo.id] && first.usage?.total == 85)
        workspace.setCompaction(chat.id, automatic: true)
        workspace.draft = "Follow up"
        workspace.send()
        await workspace.task?.value
        await workspace.task?.value
        let restored = Workspace(profile: workspace.profile)
        guard let saved = restored.chat else { fatalError("Lost archive") }
        precondition(saved.turns.count == 2 && saved.summary?.through == first.id && saved.reportedUsage?.total == 255)
        precondition(saved.messages(before: nil).count == 3 && restored.data.provider(for: owner).contextLimit == 100)
        restored.branch(first, retry: false)
        guard let branch = restored.selected else { fatalError("Missing branch") }
        precondition(restored.images[branch]?.first?.jpeg == photo.jpeg)
        restored.clearHistory()
        precondition(!FileManager.default.fileExists(atPath: restored.attachments.appending(path: photo.id.uuidString + ".jpg").path))
        try restored.removeConnection(provider)
        precondition(restored.data.connections.isEmpty && restored.data.provider(for: owner).model.isEmpty)
    }
}
