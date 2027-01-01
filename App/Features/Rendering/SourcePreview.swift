import SwiftUI

struct SourcePreview: View {
    let source: String
    let diff: Bool
    @State private var expanded = false

    var body: some View {
        let preview = SourceOutline(source, diff: diff, expanded: expanded)
        if diff {
            HStack {
                Text(verbatim: "+\(preview.additions)").foregroundStyle(.green)
                Text(verbatim: "−\(preview.removals)").foregroundStyle(.red)
            }.font(.caption.monospacedDigit())
        }
        ScrollView(.horizontal) {
            if diff {
                LazyVStack(alignment: .leading, spacing: 1) {
                    ForEach(preview.lines.indices, id: \.self) { index in
                        let line = preview.lines[index]
                        Text(verbatim: line.isEmpty ? " " : String(line))
                            .foregroundStyle(color(line))
                            .fixedSize()
                    }
                }
            } else {
                Text(verbatim: preview.truncated ? preview.lines.joined(separator: "\n") : source)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .font(.callout.monospaced())
        .textSelection(.enabled)
        if preview.foldable {
            Button(expanded ? String(localized: "Show less") : String(localized: "Show all lines")) {
                expanded.toggle()
            }.font(.subheadline).frame(minHeight: 44)
        }
    }

    private func color(_ line: Substring) -> Color {
        if line.hasPrefix("+++") || line.hasPrefix("---") || line.hasPrefix("@@") { return .secondary }
        if line.hasPrefix("+") { return .green }
        if line.hasPrefix("-") { return .red }
        return .primary
    }
}
