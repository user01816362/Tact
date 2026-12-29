import Foundation

enum WorkspaceChecks {
    static func verify() throws {
        let route = ActivityRoute(profile: UUID(), conversation: UUID(), task: UUID(), approval: UUID())
        precondition(ActivityRoute(route.identifier) == route)
        precondition(ActivityRoute(route.identifier + "/") == nil)
        precondition(ActivityRoute("bad/" + route.identifier) == nil)
        let complete = ActivityRoute(profile: route.profile, conversation: route.conversation, task: route.task)
        precondition(complete != route && ActivityRoute(complete.identifier) == complete)
        let launch = ContainerLaunch(registry: "docker.io", repository: "library/example", tag: "1.0")!
        precondition(launch.command.contains("--network=none") && launch.command.contains("--cap-drop=ALL"))
        precondition(ContainerLaunch(registry: "docker.io", repository: "library/example", tag: "tag;echo") == nil)
        precondition(ContainerLaunch(registry: "docker.io", repository: "library/../other", tag: "1") == nil)
        let container = String(repeating: "a", count: 64)
        precondition(RemoteShell.docker(id: "invalid", offline: false) == nil)
        let row = container + "\tfixture\timage\tnone"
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
