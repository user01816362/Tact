import SwiftUI

struct SourcePreview: View {
    let source: String
    let diff: Bool
    @State private var expanded = false

    var body: some View {
        let lines = source.components(separatedBy: "\n")
        let limit = expanded ? lines.count : min(16, lines.count)
        if diff {
            let additions = lines.count { $0.hasPrefix("+") && !$0.hasPrefix("+++") }
            let removals = lines.count { $0.hasPrefix("-") && !$0.hasPrefix("---") }
            HStack {
                Text(verbatim: "+\(additions)").foregroundStyle(.green)
                Text(verbatim: "−\(removals)").foregroundStyle(.red)
            }.font(.caption.monospacedDigit())
        }
        ScrollView(.horizontal) {
            if diff {
                LazyVStack(alignment: .leading, spacing: 1) {
                    ForEach(0..<limit, id: \.self) { index in
                        let line = lines[index]
                        Text(verbatim: line.isEmpty ? " " : line)
                            .foregroundStyle(color(line))
                            .fixedSize()
                    }
                }
            } else {
                Text(verbatim: expanded ? source : lines.prefix(limit).joined(separator: "\n"))
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .font(.callout.monospaced())
        .textSelection(.enabled)
        if lines.count > 16 {
            Button(expanded ? String(localized: "Show less") : String(localized: "Show all lines")) {
                expanded.toggle()
            }.font(.subheadline).frame(minHeight: 44)
        }
    }

    private func color(_ line: String) -> Color {
        if line.hasPrefix("+++") || line.hasPrefix("---") || line.hasPrefix("@@") { return .secondary }
        if line.hasPrefix("+") { return .green }
        if line.hasPrefix("-") { return .red }
        return .primary
    }
}
