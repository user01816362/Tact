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
            if !text.isEmpty {
                HStack {
                    Spacer()
                    Button("Copy response", systemImage: "doc.on.doc") {
                        UIPasteboard.general.string = text
                    }
                    .font(.caption)
                    .labelStyle(.titleAndIcon)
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
        let rendered = (try? AttributedString(markdown: source)) ?? AttributedString(source)
        Text(rendered)
            .font(.body)
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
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
                Button("Copy code", systemImage: "doc.on.doc") {
                    UIPasteboard.general.string = code
                }
                .labelStyle(.titleAndIcon)
                .font(.caption)
                .buttonStyle(.borderless)
            }
            if language == "chart", let values = try? JSONDecoder().decode([String: Double].self, from: Data(code.utf8)),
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
