import Foundation

@main
enum WorkerMain {
    static func main() async {
        do {
            let root = FileManager.default.homeDirectoryForCurrentUser.appending(path: ".tact-worker")
            for (item, mode) in [(root, 0o700), (root.appending(path: "config.json"), 0o600)] {
                let attributes = try FileManager.default.attributesOfItem(atPath: item.path)
                guard attributes[.posixPermissions] as? Int == mode else { throw CocoaError(.fileReadNoPermission) }
            }
            let config = try WorkerStore.read(WorkerConfig.self, root.appending(path: "config.json"))
            try config.validate()
            let store = WorkerStore(root: root)
            let args = CommandLine.arguments
            if args.count == 2 && args[1] == "validate" { return }
            if args.count == 2 && args[1] == "tick" {
                try await store.tick(config)
            } else if args.count == 3, args[1] == "request", args[2].utf8.count <= 4096,
                      let data = Data(base64Encoded: args[2]) {
                let command = try JSONDecoder().decode(WorkerCommand.self, from: data)
                let response = try store.handle(command, config: config)
                FileHandle.standardOutput.write(response)
            } else { throw CocoaError(.fileReadCorruptFile) }
        } catch { exit(1) }
    }
}
