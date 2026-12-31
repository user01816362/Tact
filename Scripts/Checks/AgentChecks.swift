import Foundation

enum AgentChecks {
    @MainActor
    static func verify() async throws {
        try ExecutionChecks.verify()
        try InterfaceChecks.verify()
        let download = "https://github.com/user01816362/Tact/releases/download/compiler/Tact%2BStudio.ipa"
        let ipa = StudioRelease.Asset(name: "Tact+Studio.ipa", state: "uploaded", size: 123, browser_download_url: download)
        let framework = StudioRelease.Asset(name: "TCToolchain.framework.zip", state: "uploaded", size: 42, browser_download_url: "")
        let release = StudioRelease(tag_name: "compiler", draft: false, assets: [ipa, framework])
        let link = release.installer.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) }
        precondition(link?.scheme == "altstore" && link?.host == "install" && link?.queryItems?.first?.value == download)
        precondition(StudioRelease(tag_name: "compiler", draft: true, assets: [ipa, framework]).installer == nil)
        precondition(StudioRelease(tag_name: "compiler", draft: false, assets: [ipa]).installer == nil)
        let legacySummary = Data(#"{"chats":3,"groups":2,"active":true,"waiting":false,"updated":0}"#.utf8)
        var summary = try JSONDecoder().decode(RunSummary.self, from: legacySummary)
        precondition(summary.tasks == nil && summary.chats == 3)
        summary.tasks = 3
        summary.approvals = 2
        summary.terminals = 4
        let snapshot = try JSONDecoder().decode(RunSummary.self, from: JSONEncoder().encode(summary))
        precondition(snapshot.approvals == 2 && snapshot.tasks == 3 && snapshot.terminals == 4)
        let drawing = #"{"title":"Map","parts":[{"shape":"line","x":20,"y":20,"w":-20,"h":10}]}"#
        precondition(ReplyDrawing.parse(drawing) != nil)
        precondition(ReplyDrawing.parse(drawing.replacingOccurrences(of: "-20", with: "-21")) == nil)
        precondition(ReplyDrawing.parse(drawing.replacingOccurrences(of: "line", with: "script")) == nil)
        var receipt = ToolStep(operation: "ssh_exec", filename: nil)
        receipt.finish(.interrupted)
        precondition(receipt.expiredApproval && !receipt.unconfirmed)
        receipt.permission = .allowed
        precondition(!receipt.expiredApproval && receipt.unconfirmed)
        receipt.receivedResult = true
        receipt.finish(.failed)
        precondition(!receipt.unconfirmed)
        receipt.finish(.completed)
        precondition(!receipt.unconfirmed)
        precondition(ToolSpec.mandatoryReview.contains("browser_links"))
        let automatic = Agent(access: .automatic)
        precondition(automatic.requiresReview("browser_search"))
        precondition(automatic.requiresReview("guest_console"))
        precondition(!automatic.permittedTools.contains { $0.id == "guest_console" })
        var noFiles = automatic
        noFiles.disabledTools = ["read_file"]
        precondition(!noFiles.permittedTools.contains { $0.id == "check_swift_syntax" })
        var waiting = RunRecovery(endpoint: "https://test.invalid")
        waiting.proposal = .init(content: "Check", id: "call", operation: "list_files", input: "{}")
        let restored = try JSONDecoder().decode(RunRecovery.self, from: JSONEncoder().encode(waiting))
        precondition(restored.canResume(with: automatic))
        precondition(!restored.canResume(with: Agent(access: .off)))
        let replay = try restored.proposal?.reply()
        precondition(replay?.calls.first?.operation == "list_files")
        var current = automatic
        current.reviewTools = ["ssh_exec", "remember"]
        precondition(automatic.restricted(by: current).requiresReview("ssh_exec"))
        precondition(current.restricted(by: automatic).requiresReview("write_file"))
        precondition(!current.requiresReview("list_files"))
        current.access = .ask
        current.disabledTools = ["recall", "remember"]
        let restricted = automatic.restricted(by: current)
        precondition(restricted.access == .ask)
        precondition(current.restricted(by: automatic).disabledTools == current.disabledTools)
        precondition(automatic.restricted(by: nil).permittedTools.isEmpty)
        precondition(Agent().restricted(by: automatic).permittedTools.isEmpty)
        func call(_ name: String, _ args: [String: String]) -> ModelReply.Call {
            .init(id: UUID().uuidString, operation: name, input: "", arguments: args)
        }
        var leader = automatic
        leader.extraGrants = ["create_bot", "team_review"]
        let create = call("create_bot", ["title": "Editor", "instructions": "Review drafts"])
        precondition(leader.permits(create))
        precondition(!automatic.restricted(by: leader).permits(create))
        precondition(!leader.restricted(by: automatic).permits(create))
        var researcher = automatic
        researcher.extraGrants = ["delegate_research", "ssh_exec", "list_folder"]
        precondition(Set(researcher.researchTools.map(\.id)) == ["list_files", "list_folder", "read_file"])
        researcher.disabledTools = ["delegate", "read_file"]
        precondition(!researcher.permittedTools.contains { $0.id == "delegate_research" })
        precondition(!researcher.researchTools.contains { $0.id == "read_file" })
        var browser = automatic
        browser.extraGrants = ["browser_open"]
        let open = call("browser_open", ["url": "https://demo.invalid/path"])
        precondition(!browser.permits(open))
        browser.browserOrigin = "https://demo.invalid"
        precondition(browser.permits(open))
        for target in ["http://demo.invalid", "https://demo.invalid:444", "https://demo.invalid.other", "https://user@demo.invalid"] {
            precondition(!browser.permits(call("browser_open", ["url": target])))
        }
        let readPage = call("browser_read", ["url": "https://demo.invalid/path"])
        precondition(!browser.permits(readPage))
        let scroll = call("browser_scroll", ["url": "https://demo.invalid/path", "direction": "down"])
        precondition(!browser.permits(scroll))
        browser.extraGrants?.insert("browser_scroll")
        precondition(browser.permits(scroll) && browser.requiresReview("browser_scroll"))
        precondition(!browser.permits(call("browser_scroll", ["url": "https://demo.invalid/path", "direction": "other"])))
        browser.extraGrants?.insert("browser_read")
        precondition(browser.permits(readPage) && browser.requiresReview("browser_read"))
        precondition(!browser.permits(call("browser_read", ["url": "https://other.invalid"])))
        var moved = browser
        moved.browserOrigin = "https://changed.invalid"
        precondition(!browser.restricted(by: moved).permits(open))
        let remote = call("ssh_exec", ["command": "pwd"])
        precondition(!automatic.permits(remote))
        leader.extraGrants?.insert("ssh_exec")
        precondition(leader.permits(remote) && !leader.restricted(by: automatic).permits(remote))
        let plan = Agent(access: .plan)
        for readOnly in [plan.restricted(by: leader), leader.restricted(by: plan)] {
            precondition(readOnly.access == .plan)
            precondition(Set(readOnly.permittedTools.map(\.id)) == ToolSpec.planning)
            precondition(!readOnly.permits(create))
        }
        let alias = call("write_file", ["name": "MEMORY.md", "text": "a"])
        precondition(!restricted.permits(alias))
        precondition(!restricted.permits(call("read_file", ["name": "Memory.md"])))
        precondition(!automatic.permits(call("list_files", ["unexpected": "value"])))
        precondition(restricted.permits(call("read_file", ["name": "source.txt"])))
        let action = RunRecovery.Exchange.Result(id: "first", operation: "remember", input: #"{"text":"a"}"#, output: "Saved")
        let checkpoint = RunRecovery(endpoint: "test", exchanges: [.init(content: "", actions: [action])])
        var guided = checkpoint
        guided.exchanges[0].guidance = "Change direction"
        let restoredGuidance = try JSONDecoder().decode(RunRecovery.self, from: JSONEncoder().encode(guided))
        let messages = restoredGuidance.messages(after: [])
        precondition(messages.last?["role"] as? String == "user")
        precondition(messages.last?["content"] as? String == "Change direction")
        precondition(checkpoint.canResume(with: automatic))
        precondition(!checkpoint.canResume(with: restricted))
        precondition(RunRecovery(endpoint: "test", chatOnly: true).canResume(with: Agent()))
        do {
            try checkpoint.validate([alias])
            fatalError("Accepted repeated memory write through file alias")
        } catch Provider.Failure.duplicate {}

        do {
            try checkpoint.validate([call("ssh_exec", ["command": "pwd"]), call("ssh_exec", ["command": "pwd"])])
            fatalError("Repeated remote command")
        } catch Provider.Failure.duplicate {}
        do {
            try checkpoint.validate((0..<24).map { _ in call("list_files", [:]) })
            fatalError("Exceeded the total action budget")
        } catch Provider.Failure.limit {}
        var states = [Int: ToolStep.State]()
        let answer = try await Delegation.collect(["first", "fail", "last"], execute: { task in
            if task == "fail" { throw URLError(.timedOut) }
            return task
        }) { index, state, failure in
            states[index] = state
            precondition((failure != nil) == (index == 1))
        }
        precondition(states == [0: .completed, 1: .failed, 2: .completed])
        precondition(answer.failed && answer.text.hasPrefix("Agent 1\nfirst") && answer.text.hasSuffix("Agent 3\nlast"))
        do {
            _ = try await Delegation.collect(["cancel"], execute: { _ in throw CancellationError() }) { _, _, _ in }
            fatalError("Subagent ignored cancellation")
        } catch is CancellationError {}
        print("Tool revocation, memory aliases, partial delegation and child cancellation checks passed")
    }
}
