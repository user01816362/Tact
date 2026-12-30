import Foundation

@main
enum GroupRunner {
    static func main() throws {
        if CommandLine.arguments.last == "--shell-fixture" {
            let shell = DetachedShell(profile: UUID(), owner: UUID())
            let commands = ["first": shell.command("first", create: true)!,
                            "second": shell.command("second", create: true)!,
                            "resume": shell.command("first", create: false)!, "list": shell.listing]
            FileHandle.standardOutput.write(try JSONEncoder().encode(commands))
            return
        }
        try GroupChecks.verify()
        try WorkspaceChecks.verify()
    }
}
