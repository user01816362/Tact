import Foundation
import SwiftDiagnostics
import SwiftParser
import SwiftParserDiagnostics
import SwiftSyntax

enum SourceDiagnostics {
    @concurrent static func errors(_ source: String) async throws -> [String] {
        guard source.utf8.count <= SwiftSource.limit else { throw SwiftSource.Issue.invalid }
        try Task.checkCancellation()
        let tree = Parser.parse(source: source)
        let locations = SourceLocationConverter(fileName: "Source.swift", tree: tree)
        let diagnostics = ParseDiagnosticsGenerator.diagnostics(for: tree)
        try Task.checkCancellation()
        let errors = diagnostics.filter { $0.diagMessage.severity == .error }
        return errors.prefix(20).map { item in
            let position = locations.location(for: item.position)
            return "\(position.line):\(position.column)  \(item.message.prefix(400))"
        }
    }
}
