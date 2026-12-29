import SwiftUI
import Charts

struct CodeBlock: View {
    let language: String
    let code: String

    var body: some View {
        VStack(alignment: .leading) {
            HStack {
                Text(language.isEmpty ? String(localized: "Code") : language).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                Spacer()
                CopyTextButton(value: code, title: "Copy code").font(.caption)
            }
            if language.lowercased() == "drawing", let drawing = ReplyDrawing.parse(code) {
                DrawingView(drawing: drawing).id(code)
            } else if language.lowercased() == "chart", let values = try? JSONDecoder().decode([String: Double].self, from: Data(code.utf8)),
               (1...24).contains(values.count), values.values.allSatisfy({ abs($0) < 1e15 }) {
                Chart(values.keys.sorted(), id: \.self) { label in
                    BarMark(x: .value("Value", values[label] ?? 0), y: .value("Category", label))
                }.frame(height: max(120, CGFloat(values.count) * 36))
            } else {
                ScrollView(.horizontal) {
                    Text(verbatim: code)
                        .environment(\.layoutDirection, .leftToRight)
                        .font(.callout.monospaced())
                        .textSelection(.enabled)
                }
            }
        }.padding().background(.quaternary, in: RoundedRectangle(cornerRadius: 14))
    }
}
