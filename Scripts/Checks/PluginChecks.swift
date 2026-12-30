import Foundation

enum PluginChecks {
    static func verify() throws {
        try authorization()
        let repo = GitHubRepository(name: "example/project", token: "fixture")!
        precondition(repo.request(.runs).url?.path == "/repos/example/project/actions/runs")
        precondition(repo.request(.issues).url?.absoluteString.contains("fixture") == false)
        precondition(GitHubRepository(name: "example/..", token: "") == nil)
        precondition((try? repo.dispatchRequest(123, ref: "main")) == nil)
        let runner = GitHubRepository(name: "example/project", token: "fixture", dispatchEnabled: true)!
        precondition(ToolSpec.mandatoryReview.contains("github_dispatch"))
        precondition((try? runner.dispatchRequest(0, ref: "main")) == nil)
        precondition((try? runner.dispatchRequest(123, ref: "main\nother")) == nil)
        var receipt = ToolStep(operation: "github_dispatch", filename: nil)
        receipt.permission = .allowed
        receipt.finish(.interrupted)
        precondition(receipt.unconfirmed && receipt.workflowURL == nil)
        receipt.workflowRepository = runner.name
        receipt.workflowRun = 456
        receipt.receivedResult = true
        precondition(!receipt.unconfirmed && receipt.workflowURL?.path == "/example/project/actions/runs/456")
        let dispatch = try runner.dispatchRequest(123, ref: "main")
        precondition(dispatch.url?.path == "/repos/example/project/actions/workflows/123/dispatches")
        precondition(dispatch.httpMethod == "POST" && !runner.publishing)
        let writer = GitHubRepository(name: "example/project", token: "fixture", publishing: true)!
        let fields = ["title": "Review", "body": "Changes", "base": "main", "head": "topic"]
        precondition((try? repo.publication("github_issue", fields: fields)) == nil)
        let sha = String(repeating: "a", count: 40)
        let branches = GitHubRepository(name: repo.name, token: "fixture", branchCreation: true)!
        precondition(ToolSpec.mandatoryReview.contains("github_branch"))
        precondition((try? writer.createBranchRequest("new", sha: sha)) == nil)
        precondition((try? branches.createBranchRequest("new", sha: "HEAD")) == nil)
        for name in ["-force", "a//b", "a.lock", "a..b", "a b", "/tmp", "refs/heads/test"] {
            precondition((try? branches.createBranchRequest(name, sha: sha)) == nil)
        }
        var staged = GitChangeset(branch: "main", parent: sha, tree: sha)
        try staged.stage("Sources/example.swift", text: "let answer = 42")
        precondition(staged.files.count == 1)
        for path in ["../escape", ".git/config", "a//b", "Sources", "Sources/example.swift/a"] {
            precondition((try? staged.stage(path, text: "bad")) == nil)
        }
        let merger = GitHubRepository(name: repo.name, token: "fixture", merging: true)!
        let merge = try merger.mergeRequest(number: "42", head: sha)
        precondition(merge.httpMethod == "PUT" && merge.url?.path == "/repos/example/project/pulls/42/merge")
        precondition((try? repo.mergeRequest(number: "42", head: sha)) == nil)
        precondition((try? merger.mergeRequest(number: "0", head: sha)) == nil)
        precondition((try? merger.mergeRequest(number: "42", head: "main")) == nil)
        precondition((try? repo.comparisonRequest(base: "../bad", head: sha)) == nil)
        precondition(ToolSpec.mandatoryReview.isSuperset(of: ["github_compare", "github_merge"]))
        let editor = GitHubRepository(name: repo.name, token: "fixture", fileUpdates: true)!
        var change = ["branch": "topic", "path": "src/a.swift", "message": "Update", "text": "let a = 1", "sha": sha]
        let update = try editor.updateFileRequest(change)
        precondition(update.httpMethod == "PUT" && update.url?.path == "/repos/example/project/contents/src/a.swift")
        precondition(ToolSpec.mandatoryReview.isSuperset(of: ["github_update_file", "github_file"]))
        precondition((try? branches.updateFileRequest(change)) == nil)
        for path in ["../file", "/outside", "a//b", ".github/workflows/a.yml", "a?ref=wrong"] {
            change["path"] = path
            precondition((try? editor.updateFileRequest(change)) == nil)
        }
        let branch = try branches.createBranchRequest("feature/new", sha: sha)
        precondition(branch.httpMethod == "POST" && branch.url?.path == "/repos/example/project/git/refs")
        let created = try JSONSerialization.data(withJSONObject: ["ref": "refs/heads/feature/new", "object": ["sha": sha]] as [String: Any])
        let confirmed = try GitHubRepository.confirmsBranch(created, branch: "feature/new", sha: sha)
        precondition(confirmed)
        let draft = try writer.publication("github_draft", fields: fields)
        precondition(draft.url?.absoluteString == "https://api.github.com/repos/example/project/pulls")
        let payload = try JSONSerialization.jsonObject(with: draft.httpBody!) as? [String: Any]
        precondition(payload?["draft"] as? Bool == true && draft.httpMethod == "POST")
        let runs = try GitHubRepository.decode(Data(#"{"workflow_runs":[{"name":"Test","conclusion":"success"}]}"#.utf8), .runs)
        precondition(runs == ["Test · success"])
        let jobs = try JSONDecoder().decode(WorkflowReport.Jobs.self, from: Data(#"{"jobs":[{"id":42,"name":"iOS","status":"completed","conclusion":"failure","head_sha":"1234567890abcdef","check_run_url":"https://example.invalid/check-runs/92","steps":[{"name":"Archive","conclusion":"failure"}]}]}"#.utf8))
        precondition(jobs.jobs.first?.check == 92 && jobs.jobs.first?.summary.contains("Archive") == true)
        precondition(WorkflowReport.Query.annotations(92).path == "check-runs/92/annotations")
        let registry = Data("""
        {"servers":[{"_meta":{"io.modelcontextprotocol.registry/official":{"status":"active","isLatest":true}},
        "server":{"name":"example/demo","icons":[{"src":"https://localhost/image.png"},
        {"src":"https://raw.githubusercontent.com/example/demo/main/icon.png"}],"remotes":[{"type":"streamable-http","url":"https://fixture.invalid/mcp"},
        {"type":"streamable-http","url":"http://invalid.invalid/mcp"},{"type":"sse","url":"https://invalid.invalid/"},
        {"type":"streamable-http","url":"https://invalid.invalid/key","headers":[{"name":"X-Key","isRequired":true}]}]}},
        {"_meta":{"io.modelcontextprotocol.registry/official":{"status":"deprecated","isLatest":true}},
        "server":{"name":"old/server","remotes":[{"type":"streamable-http","url":"https://old.invalid/mcp"}]}}],
        "metadata":{"nextCursor":"abc"}}
        """.utf8)
        let listing = try PluginDirectory.decode(registry)
        precondition(listing.entries.first?.icon?.host == "raw.githubusercontent.com")
        precondition(PluginDirectory.iconURL("https://raw.githubusercontent.com.invalid/icon.png") == nil)
        let endpoint = "https://fixture.invalid/mcp"
        precondition(listing.entries.map(\.id) == [endpoint] && listing.next == "abc")
        for invalid in ["http://server.invalid", "https://server.invalid?token=x", "https://user@server.invalid"] {
            precondition(PluginServer.url(invalid) == nil)
        }
        let input = Data("""
        {"jsonrpc":"2.0","id":"a","result":{"tools":[
          {"name":"describe","inputSchema":{"type":"object"}},
          {"name":"unsupported","inputSchema":{"type":"array"}}]}}
        """.utf8)
        let page = try MCPProtocol.page(input, id: "a")
        guard let tool = page.tools.first, page.tools.count == 1, page.skipped == 1 else { fatalError("Tool discovery") }
        do {
            _ = try MCPProtocol.page(input, id: "other")
            fatalError("Mismatched JSON-RPC ID")
        } catch MCPProtocol.Failure.invalid {}
        let request = try MCPProtocol.request(id: "b", endpoint: endpoint, token: "fixture", tool: tool)
        precondition(request.value(forHTTPHeaderField: "Mcp-Name") == tool.name)
        precondition(request.value(forHTTPHeaderField: "Mcp-Method") == "tools/call")
        precondition(request.value(forHTTPHeaderField: "Authorization") == "Bearer fixture")
        precondition(!String(decoding: request.httpBody!, as: UTF8.self).contains("fixture"))
        var reader = MCPEventReader(id: "b")
        let progress = #"{"jsonrpc":"2.0","method":"notifications/progress"}"#
        let result = #"{"jsonrpc":"2.0","id":"b","result":{"content":[{"type":"text","text":"done"}]}}"#
        let events = "data: \(progress)\r\n\r\ndata: \(result)\n\n"
        let frames = try events.utf8.compactMap { try reader.append($0) }
        precondition(frames.count == 1)
        let output = try MCPProtocol.output(frames[0], id: "b")
        precondition(output.text == "done" && !output.failed)
        let server = PluginServer(id: UUID(), endpoint: endpoint, authenticated: true, name: "Example", tools: [tool])
        let original = Agent(access: .ask, pluginServers: [server])
        var live = original
        precondition(original.restricted(by: live).pluginBinding(for: tool.operation) != nil)
        live.pluginServers?[0].enabled = false
        precondition(original.restricted(by: live).pluginBinding(for: tool.operation) == nil)
        precondition(PluginServer.canonicalArguments("[]") == nil)
        precondition(PluginServer.canonicalArguments(#"{"a":1,"b":2}"#) ==
                     PluginServer.canonicalArguments(#"{"b":2,"a":1}"#))
        print("Plugin transport, framing, selection and revocation checks passed")
    }

    private static func authorization() throws {
        let base = URL(string: "https://fixture.invalid")!
        let server = PluginAuthorization(resource: base.appending(path: "mcp"), issuer: base.absoluteString,
                                         authorization: base.appending(path: "authorize"),
                                         registration: base.appending(path: "register"), token: base.appending(path: "token"))
        let credentials = try PluginSession(fields: ["token_type": "Bearer", "access_token": "example",
            "refresh_token": "abc+xyz", "expires_in": 60], client: "demo", endpoint: server.token, resource: server.resource)
        let refresh = try credentials.renewalRequest()
        precondition(refresh.url == server.token && refresh.httpMethod == "POST")
        precondition(String(decoding: refresh.httpBody!, as: UTF8.self).contains("refresh_token=abc%2Bxyz"))
        precondition((try? PluginSession(fields: ["token_type": "Bearer", "access_token": "test"], client: "demo",
            endpoint: URL(string: "https://other.invalid/token")!, resource: server.resource)) == nil)
        let login = PluginLogin(server: server, client: "test")
        precondition(login.start.query?.contains("code_challenge_method=S256") == true)
        let callback = PluginAuthorization.redirect + "?state=" + login.state + "&code=abc%2Bxyz"
        let request = try login.exchangeRequest(URL(string: callback)!)
        precondition(request.url == server.token && request.httpMethod == "POST")
        precondition(String(decoding: request.httpBody!, as: UTF8.self).contains("abc%2Bxyz"))
        for invalid in [callback + "&code=b", callback + "&iss=other", callback + "&error=denied",
                        callback.replacingOccurrences(of: login.state, with: "wrong"),
                        callback.replacingOccurrences(of: "/plugins/", with: "/other/")] {
            precondition((try? login.exchangeRequest(URL(string: invalid)!)) == nil)
        }
    }
}
