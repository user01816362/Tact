import SwiftUI
import Charts

struct ReplyView: View {
    let text: String

    var body: some View {
        let sections = text.components(separatedBy: "```")
        VStack(alignment: .leading, spacing: 10) {
            ForEach(sections.indices, id: \.self) { index in
                if index.isMultiple(of: 2) {
                    MarkdownBody(source: sections[index])
                } else {
                    CodeBlock(source: sections[index])
                }
            }
        }
        .contextMenu {
            Button("Copy response", systemImage: "doc.on.doc") { UIPasteboard.general.string = text }
        }
    }
}

private struct MarkdownBody: View {
    let source: String

    var body: some View {
        let lines = source.components(separatedBy: .newlines)
        VStack(alignment: .leading, spacing: 4) {
            ForEach(lines.indices, id: \.self) { index in
                let line = lines[index]
                let level = line.prefix { $0 == "#" }.count
                let heading = (1...6).contains(level) && line.dropFirst(level).first == " "
                let value = heading ? String(line.dropFirst(level + 1)) :
                    (line.hasPrefix("- ") ? "• " + String(line.dropFirst(2)) : line)
                let inline = try? AttributedString(markdown: value, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))
                Text(inline ?? AttributedString(value))
                    .font(heading ? (level == 1 ? .title2.bold() : .headline) : .body)
                    .padding(.top, heading ? 8 : 0)
            }
        }
    }
}

private struct CodeBlock: View {
    let source: String

    var body: some View {
        let parts = source.split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: false)
        let language = String(parts.first ?? "")
        let code = parts.count == 2 ? String(parts[1]) : source
        VStack(alignment: .leading) {
            HStack {
                Text(language).font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Copy", systemImage: "doc.on.doc") { UIPasteboard.general.string = code }
                    .labelStyle(.iconOnly)
            }
            if language == "chart", let values = try? JSONDecoder().decode([String: Double].self, from: Data(code.utf8)),
               (1...24).contains(values.count), values.values.allSatisfy({ abs($0) < 1e15 }) {
                Chart(values.keys.sorted(), id: \.self) { label in
                    BarMark(x: .value("Value", values[label] ?? 0), y: .value("Category", label))
                }.frame(height: max(120, CGFloat(values.count) * 36))
            } else {
                ScrollView(.horizontal) { Text(verbatim: code).font(.callout.monospaced()) }
            }
        }.padding().background(.quaternary, in: RoundedRectangle(cornerRadius: 14))
    }
}
