import SwiftUI

struct ReplyView: View {
    let text: String
    let storeID: UUID
    @State private var stream = ReplyBlock.Stream()

    var body: some View {
        let blocks = stream.blocks(for: text)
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
                case .quote(let source):
                    MarkdownBody(source: source)
                        .foregroundStyle(.secondary)
                        .padding(.leading, 14)
                        .overlay(alignment: .leading) { Capsule().fill(.tertiary).frame(width: 3) }
                case .rule:
                    Divider().padding(.vertical, 4)
                case let .list(marker, text, indent):
                    HStack(alignment: .firstTextBaseline, spacing: 9) {
                        switch marker {
                        case "checked": Image(systemName: "checkmark.circle.fill").accessibilityLabel("Checked")
                        case "unchecked": Image(systemName: "circle").accessibilityLabel("Unchecked")
                        default: Text(verbatim: marker).monospacedDigit()
                        }
                        MarkdownBody(source: text)
                    }
                    .padding(.leading, CGFloat(indent) * 16)
                    .accessibilityElement(children: .combine)
                case .table(let table):
                    MarkdownGrid(table: table)
                }
            }
        }
        .modifier(ReplyLinks(storeID: storeID))
    }
}

struct MarkdownBody: View {
    let source: String

    var body: some View {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        let rendered = (try? AttributedString(markdown: source, options: options)) ?? AttributedString(source)
        Text(rendered)
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct MarkdownGrid: View {
    let table: ReplyTable

    var body: some View {
        ScrollView(.horizontal) {
            Grid(alignment: .leading, horizontalSpacing: 22, verticalSpacing: 9) {
                GridRow {
                    ForEach(table.headings.indices, id: \.self) { column in
                        cell(table.headings[column])
                            .fontWeight(.semibold)
                            .gridColumnAlignment(alignment(table.alignment[column]))
                            .accessibilityAddTraits(.isHeader)
                    }
                }
                Divider().gridCellUnsizedAxes(.horizontal)
                ForEach(table.rows.indices, id: \.self) { row in
                    GridRow {
                        ForEach(table.headings.indices, id: \.self) { column in
                            cell(table.rows[row][column])
                                .accessibilityLabel("\(table.headings[column]), \(table.rows[row][column])")
                        }
                    }
                }
            }
            .font(.subheadline.monospacedDigit())
            .padding(.vertical, 6)
        }
    }

    private func cell(_ value: String) -> some View {
        MarkdownBody(source: value)
            .fixedSize(horizontal: true, vertical: false)
    }

    private func alignment(_ rule: ReplyTable.Alignment) -> HorizontalAlignment {
        switch rule {
        case .leading: .leading
        case .center: .center
        case .trailing: .trailing
        }
    }
}
