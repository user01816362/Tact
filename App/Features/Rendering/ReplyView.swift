import SwiftUI
import Charts

struct ReplyView: View {
    let text: String

    var body: some View {
        let blocks = ReplyBlock.parse(text)
        VStack(alignment: .leading, spacing: 10) {
            ForEach(blocks) { block in
                switch block.content {
                case .prose(let source):
                    MarkdownBody(source: source)
                case let .heading(level, title):
                    MarkdownBody(source: title)
                        .font(level == 1 ? .title2.bold() : level == 2 ? .title3.bold() : .headline)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.top, block.id == blocks.first?.id ? 0 : 6)
                case let .code(language, code):
                    CodeBlock(language: language, code: code)
                }
            }
            if !blocks.isEmpty {
                HStack {
                    Spacer()
                    Button("Copy response", systemImage: "doc.on.doc") {
                        UIPasteboard.general.string = text
                    }
                    .font(.subheadline)
                    .labelStyle(.iconOnly)
                    .frame(minWidth: 44, minHeight: 44)
                    .buttonStyle(.borderless)
                }
                .padding(.top, 2)
            }
        }
    }
}

private struct MarkdownBody: View {
    let source: String

    var body: some View {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        let rendered = (try? AttributedString(markdown: source, options: options)) ?? AttributedString(source)
        Text(rendered)
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct CodeBlock: View {
    let language: String
    let code: String

    var body: some View {
        VStack(alignment: .leading) {
            HStack {
                Text(language.isEmpty ? "Code" : language).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                Spacer()
                Button("Copy code", systemImage: "doc.on.doc") {
                    UIPasteboard.general.string = code
                }
                .labelStyle(.titleAndIcon)
                .font(.caption)
                .buttonStyle(.borderless)
            }
            if language.lowercased() == "chart", let values = try? JSONDecoder().decode([String: Double].self, from: Data(code.utf8)),
               (1...24).contains(values.count), values.values.allSatisfy({ abs($0) < 1e15 }) {
                Chart(values.keys.sorted(), id: \.self) { label in
                    BarMark(x: .value("Value", values[label] ?? 0), y: .value("Category", label))
                }.frame(height: max(120, CGFloat(values.count) * 36))
            } else {
                ScrollView(.horizontal) {
                    Text(verbatim: code)
                        .font(.callout.monospaced())
                        .textSelection(.enabled)
                }
            }
        }.padding().background(.quaternary, in: RoundedRectangle(cornerRadius: 14))
    }
}
