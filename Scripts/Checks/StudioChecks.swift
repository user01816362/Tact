import Foundation

@main
enum StudioChecks {
    static func main() throws {
        let directory = URL(filePath: CommandLine.arguments[1])
        let sdk = URL(filePath: CommandLine.arguments[2])
        let project = StudioProject(sources: directory, sdk: sdk)
        try SwiftSource.save("func value() -> Int { 42 }", directory: directory, name: "Value", original: nil)
        try SwiftSource.save("public func answer() -> Int { value() }", directory: directory, name: "Answer", original: nil)
        let object = try project.compile { arguments in
            let process = Process()
            process.executableURL = URL(filePath: "/usr/bin/xcrun")
            process.arguments = ["swiftc", "-frontend"] + arguments.dropFirst()
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus == 0
        }
        try FileManager.default.removeItem(at: object)
        do {
            _ = try project.compile { arguments in
                let output = arguments[arguments.firstIndex(of: "-o")! + 1]
                try Data(repeating: 0, count: 16).write(to: URL(filePath: output))
                return true
            }
            fatalError("Accepted invalid object")
        } catch StudioProject.Issue.compiler {}
    }
}
