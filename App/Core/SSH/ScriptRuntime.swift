import Foundation

enum ScriptRuntime: String, CaseIterable, Sendable {
    case python = "python3"
    case node = "node"

    var name: String {
        switch self {
        case .python: "Python 3"
        case .node: "JavaScript (Node.js)"
        }
    }

    static var discovery: String {
        let names = allCases.map(\.rawValue).joined(separator: " ")
        return "for lang in " + names + "; do if command -v \"$lang\" >/dev/null; then echo \"$lang\"; fi; done"
    }

    static func discovered(_ output: String) -> [Self] {
        let names = Set(output.split(whereSeparator: \.isNewline).map(String.init))
        return allCases.filter { names.contains($0.rawValue) }
    }

    func command(_ source: String) -> String? {
        guard (1...4096).contains(source.utf8.count), !source.utf8.contains(0) else { return nil }
        let input = source.replacingOccurrences(of: "'", with: "'\"'\"'")
        let command = "printf '%s' '" + input + "' | " + rawValue + " -"
        return command.utf8.count <= 4096 ? command : nil
    }
}
