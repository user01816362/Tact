import Foundation

struct ReplyBlock: Identifiable {
    // Streaming appends text, so the start line stays stable as the final block grows.
    let id: Int
    let content: Content

    enum Content {
        case prose(String)
        case heading(level: Int, text: String)
        case code(language: String, text: String)
    }

    static func parse(_ source: String) -> [ReplyBlock] {
        var blocks: [ReplyBlock] = []
        var lines: [String] = []
        var start = 0
        var fence: (marker: String, language: String)?

        func flush() {
            guard !lines.isEmpty else { return }
            let text = lines.joined(separator: "\n")
            if let fence {
                blocks.append(ReplyBlock(id: start, content: .code(language: fence.language, text: text)))
            } else {
                blocks.append(ReplyBlock(id: start, content: .prose(text)))
            }
            lines.removeAll(keepingCapacity: true)
        }

        for (number, raw) in source.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).enumerated() {
            let line = String(raw)
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if let open = fence {
                if trimmed.hasPrefix(open.marker) && trimmed.allSatisfy({ $0 == open.marker.first }) {
                    flush()
                    fence = nil
                } else {
                    lines.append(line)
                }
                continue
            }

            if let first = trimmed.first, first == "`" || first == "~" {
                let marker = trimmed.prefix { $0 == first }
                let info = trimmed.dropFirst(marker.count)
                if marker.count >= 3 && !info.contains(first) {
                    flush()
                    fence = (String(marker), String(info.split(whereSeparator: \.isWhitespace).first ?? ""))
                    start = number
                    continue
                }
            }

            let level = trimmed.prefix { $0 == "#" }.count
            if (1...6).contains(level), trimmed.dropFirst(level).first == " " {
                flush()
                let title = String(trimmed.dropFirst(level + 1))
                blocks.append(ReplyBlock(id: number, content: .heading(level: level, text: title)))
            } else if trimmed.isEmpty {
                flush()
            } else {
                if lines.isEmpty { start = number }
                if line.hasPrefix("- ") || line.hasPrefix("* ") {
                    lines.append("• " + line.dropFirst(2))
                } else {
                    lines.append(line)
                }
            }
        }
        flush()
        return blocks
    }
}
