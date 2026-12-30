import SwiftUI

struct AgentMark: View {
    let agent: Agent
    var size: CGFloat = 40

    private var initials: String {
        let words = agent.name.split(whereSeparator: \.isWhitespace)
        let letters = words.prefix(2).compactMap(\.first)
        return letters.isEmpty ? "?" : String(letters).uppercased()
    }

    var body: some View {
        ZStack {
            Circle().fill(AgentAccent.color(for: agent.accent).opacity(0.2))
                .overlay { Circle().stroke(AgentAccent.color(for: agent.accent), lineWidth: 2) }
            if let symbol = agent.symbol {
                Image(systemName: symbol)
                    .imageScale(.medium)
            } else {
                Text(verbatim: initials)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
        }
        .font(.system(size: size * 0.41, weight: .semibold, design: .rounded))
        .foregroundStyle(.primary)
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

enum AgentAccent: String, CaseIterable {
    case blue, indigo, purple, pink, orange, green, teal

    static func color(for name: String?) -> Color {
        if let name, name.count == 7, name.hasPrefix("#"), let value = UInt32(name.dropFirst(), radix: 16) {
            return Color(.sRGB, red: Double(value >> 16) / 255, green: Double((value >> 8) & 255) / 255,
                         blue: Double(value & 255) / 255, opacity: 1)
        }
        guard let name, let accent = AgentAccent(rawValue: name) else { return .primary }
        return switch accent {
        case .blue: .blue
        case .indigo: .indigo
        case .purple: .purple
        case .pink: .pink
        case .orange: .orange
        case .green: .green
        case .teal: .teal
        }
    }
}
