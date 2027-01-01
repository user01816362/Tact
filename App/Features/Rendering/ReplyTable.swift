import Foundation

struct ReplyTable: Equatable {
    enum Alignment: Equatable { case leading, center, trailing }
    let headings: [String]
    let alignment: [Alignment]
    let rows: [[String]]

    init?(_ lines: [String]) {
        guard (2...102).contains(lines.count), lines[0].contains("|"),
              lines[1].contains("|") else { return nil }
        let header = Self.cells(lines[0])
        let rules = Self.cells(lines[1])
        guard (1...12).contains(header.count), header.count == rules.count,
              rules.allSatisfy({ $0.wholeMatch(of: #/:?-{3,}:?/#) != nil }) else { return nil }
        let body = lines.dropFirst(2).map(Self.cells)
        guard body.allSatisfy({ $0.count == header.count }) else { return nil }
        headings = header
        alignment = rules.map {
            if $0.hasSuffix(":") { return $0.hasPrefix(":") ? .center : .trailing }
            return .leading
        }
        rows = body
    }

    private static func cells(_ line: String) -> [String] {
        var cells: [String] = []
        var value = ""
        var escaped = false
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        for character in trimmed {
            if escaped {
                if character != "|" { value.append("\\") }
                value.append(character)
                escaped = false
            } else if character == "\\" {
                escaped = true
            } else if character == "|" {
                cells.append(value.trimmingCharacters(in: .whitespaces))
                value = ""
            } else {
                value.append(character)
            }
        }
        if escaped { value.append("\\") }
        if trimmed.first == "|", !cells.isEmpty { cells.removeFirst() }
        if !value.isEmpty { cells.append(value.trimmingCharacters(in: .whitespaces)) }
        return cells
    }
}
