import SwiftUI

struct AgentIdentitySection: View {
    @Binding var agent: Agent
    var title: LocalizedStringKey = "Agent"

    var includeInstructions = true

    private let symbols: [(name: LocalizedStringKey, image: String)] = [
        ("Writing", "pencil"), ("Code", "chevron.left.forwardslash.chevron.right"),
        ("Research", "magnifyingglass"), ("Files", "folder"), ("Web", "globe"),
        ("Calendar", "calendar"), ("Tasks", "checklist"), ("Data", "chart.bar"),
        ("Automation", "gearshape.2"), ("Messages", "bubble.left.and.bubble.right"), ("Chat", "text.bubble.fill")
    ]

    var body: some View {
        Section(title) {
            HStack(spacing: 12) {
                AgentMark(agent: agent)
                TextField("Name", text: $agent.name)
                    .textContentType(.nickname)
            }
            TextField("Role (optional)", text: Binding(
                get: { agent.role ?? "" }, set: { agent.role = $0.isEmpty ? nil : $0 }
            ))
            Picker("Icon", selection: $agent.symbol) {
                Text("Initials").tag(nil as String?)
                ForEach(symbols, id: \.image) { symbol in
                    Label(symbol.name, systemImage: symbol.image).tag(Optional(symbol.image))
                }
            }
            Picker("Color", selection: $agent.accent) {
                Text("Default").tag(nil as String?)
                ForEach(AgentAccent.allCases, id: \.self) { accent in
                    Label {
                        Text(DisplayText.label(accent.rawValue.capitalized))
                    } icon: {
                        Image(systemName: "circle.fill")
                            .foregroundStyle(AgentAccent.color(for: accent.rawValue))
                    }
                    .tag(Optional(accent.rawValue))
                }
            }
        }
        if includeInstructions {
            Section("Instructions") {
                TextField("Instructions", text: $agent.instructions, axis: .vertical)
                    .lineLimit(5...12)
            }
        }
    }
}
