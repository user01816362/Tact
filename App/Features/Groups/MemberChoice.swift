import SwiftUI

struct MemberChoice: View {
    let member: Agent
    let order: Int?
    let paused: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                AgentMark(agent: member, size: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text(member.name).foregroundStyle(.primary)
                    if paused { Text("Paused").font(.caption).foregroundStyle(.secondary) }
                }
                Spacer()
                if let order {
                    Image(systemName: "\(order + 1).circle.fill").foregroundStyle(.tint)
                        .accessibilityLabel("Reply position \(order + 1)")
                } else {
                    Image(systemName: "circle").foregroundStyle(.secondary)
                        .accessibilityLabel("Not selected")
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(order == nil ? [] : .isSelected)
    }
}

struct GroupMark: View {
    @Environment(\.layoutDirection) private var direction
    let members: [Agent]
    private var offset: CGFloat { direction == .rightToLeft ? -8 : 8 }
    var body: some View {
        ZStack {
            if let first = members.first, let last = members.dropFirst().first {
                AgentMark(agent: first, size: 32).offset(x: -offset, y: -8)
                AgentMark(agent: last, size: 32)
                    .background(.background, in: Circle())
                    .overlay { Circle().stroke(.background, lineWidth: 2) }
                    .offset(x: offset, y: 8)
            } else if let first = members.first {
                AgentMark(agent: first, size: 44)
            } else {
                Image(systemName: "person.2").font(.title3)
                    .frame(width: 46, height: 46)
                    .background(.quaternary, in: Circle())
            }
        }
        .frame(width: 48, height: 48)
        .accessibilityHidden(true)
    }
}
