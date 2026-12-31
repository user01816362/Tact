import Foundation

enum WorkspaceChecks {
    private static func verifyWorkScope() {
        let active = UUID(), parallel = UUID(), waiting = UUID(), other = UUID()
        let latest = UUID(), previous = UUID()
        let scope = WorkScope(running: [active, parallel], pending: [waiting],
                              finished: [active: [previous], waiting: [latest, previous]])
        precondition(scope.includes(active, task: latest, latest: latest))
        precondition(scope.includes(active, task: previous, latest: latest))
        precondition(scope.includes(parallel, task: latest, latest: latest))
        precondition(scope.latestOnly(parallel) && !scope.latestOnly(active))
        precondition(!scope.includes(parallel, task: previous, latest: latest))
        precondition(!scope.includes(waiting, task: latest, latest: latest))
        precondition(scope.includes(waiting, task: previous, latest: latest))
        precondition(!scope.includes(other))
    }

    static func verify() throws {
        verifyWorkScope()
        let owner = UUID()
        let profile = UUID()
        let now = Date()
        var item = ScheduledPrompt(owner: owner, bot: true, instructions: "", endpoint: "fixture",
                                   model: "fixture", prompt: "test", date: now)
        precondition(!item.eligible(at: now.addingTimeInterval(-1)) && item.eligible(at: now))
        precondition(!item.eligible(at: now.addingTimeInterval(300)))
        item.background = true
        precondition(item.eligible(at: now.addingTimeInterval(3599)) && !item.eligible(at: now.addingTimeInterval(3600)))
        item.blocked = true
        precondition(!item.eligible(at: now))
        let remote = DetachedShell(profile: profile, owner: owner)
        precondition(remote.listing.contains(owner.uuidString) && remote.listing.contains(profile.uuidString))
        precondition(remote.command("build-2", create: true)?.contains("dtach -c ./build-2 ") == true)
        precondition(remote.command("build-2", create: false)?.contains("dtach -a ./build-2 ") == true)
        for name in ["", ".", "../bad", "-a", "a b", "a;id", "a\nb", String(repeating: "a", count: 33)] {
            precondition(remote.command(name, create: true) == nil && remote.command(name, create: false) == nil)
        }
        precondition(DetachedShell.names("two\none\none\n../bad\n") == ["one", "two"])
        let route = ActivityRoute(profile: UUID(), conversation: UUID(), task: UUID(), approval: UUID())
        precondition(ActivityRoute(route.identifier) == route)
        precondition(ActivityRoute(route.identifier + "/") == nil)
        precondition(ActivityRoute("bad/" + route.identifier) == nil)
        let complete = ActivityRoute(profile: route.profile, conversation: route.conversation, task: route.task)
        precondition(complete != route && ActivityRoute(complete.identifier) == complete)
        let launch = ContainerLaunch(registry: "docker.io", repository: "library/example", tag: "1.0")!
        precondition(launch.installCommand.hasPrefix("docker image pull --quiet docker.io/library/example:1.0"))
        precondition(!launch.installCommand.contains("container run"))
        precondition(launch.command.contains("--network=none") && launch.command.contains("--cap-drop=ALL"))
        precondition(ContainerLaunch(registry: "docker.io", repository: "library/example", tag: "tag;echo") == nil)
        precondition(ContainerLaunch(registry: "docker.io", repository: "library/../other", tag: "1") == nil)
        let container = String(repeating: "a", count: 64)
        precondition(RemoteShell.docker(id: "invalid", offline: false) == nil)
        let row = container + "\tfixture\timage\tnone"
        let managed = ManagedContainer(Substring(container + "\t" + launch.name + "\texited"))!
        let label = ManagedContainer.label(profile: profile, owner: owner)
        precondition(launch.command(profile: profile, owner: owner).contains(label))
        let start = managed.change(profile: profile, owner: owner)
        precondition(start.contains(label) && start.contains("NetworkMode") && start.hasSuffix("start " + container))
        precondition(ManagedContainer("invalid\ttact-test\trunning") == nil)
        let matches = RemoteContainer.parse(row + "\n" + row + "\ninvalid\tname\timage\tnone")
        precondition(matches.count == 1 && matches.first?.networks == "none")
        let offline = RemoteShell.docker(id: container, offline: true)!
        let prepared = offline.prepare("printf 'hello'")
        precondition(prepared.contains("HostConfig.NetworkMode") && prepared.contains("|| exit 125"))
        precondition(prepared.contains("docker container exec " + container + " /bin/sh -c "))
        precondition(prepared.hasSuffix(#"'printf '"'"'hello'"'"''"#))
        precondition(RemoteShell.host.prepare("pwd") == "pwd")
        let reserved = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
        let mapped = BrowserStoreID.resolve(reserved)
        precondition(mapped != reserved && mapped == BrowserStoreID.resolve(BrowserStoreID.originalProfile))
        precondition(mapped.uuid.6 >> 4 == 4)
        let bot = UUID()
        precondition(BrowserStoreID.resolve(bot) == bot && mapped != bot)

        let manager = FileManager.default
        let base = manager.temporaryDirectory.appending(path: UUID().uuidString)
        let root = base.appending(path: "Owner")
        let outside = base.appending(path: "Other")
        try manager.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? manager.removeItem(at: base) }
        try manager.createDirectory(at: outside, withIntermediateDirectories: true)
        try manager.createSymbolicLink(at: root.appending(path: "Alias"), withDestinationURL: outside)
        try manager.createDirectory(at: root.appending(path: "Docs"), withIntermediateDirectories: false)
        let listing = try WorkspacePath.listing(root)
        precondition(listing == "Docs/")
        precondition(WorkspacePath.resolve("Docs/Plan.md", under: root)?.lastPathComponent == "Plan.md")
        for path in ["", "/absolute", "a//b", "../memory.md", "a/../b", "./b", "a/b/c/d/e/f/g/h/i", "Alias/private"] {
            precondition(WorkspacePath.resolve(path, under: root) == nil)
        }
        print("Stable browser IDs and workspace path isolation passed")
    }
}
