import SwiftUI

extension Workspace {
    // Only one trailing item may be pinned. Pending decisions take precedence.
    var primaryActionPlacement: ToolbarItemPlacement {
        pendingReviews.isEmpty ? .topBarPinnedTrailing : .topBarTrailing
    }
}

struct WorkToolbar: ToolbarContent {
    @Environment(Workspace.self) private var workspace

    private var indicator: (title: String, icon: String, color: Color)? {
        if !workspace.pendingReviews.isEmpty {
            return (String(localized: "Approval needed"), "exclamationmark.circle.fill", .orange)
        }
        if workspace.running != nil || !workspace.parallelReplies.isEmpty {
            return (String(localized: "In progress"), "arrow.triangle.2.circlepath", .primary)
        }
        guard let latest = workspace.recentWork.first else { return nil }
        let title = DisplayText.label(latest.status)
        switch latest.status {
        case "Completed": return (title, "checkmark.circle.fill", .green)
        case "Stopped", "Interrupted": return (title, "stop.circle", .secondary)
        default: return (title, "exclamationmark.triangle.fill", .red)
        }
    }

    var body: some ToolbarContent {
        if let indicator {
            ToolbarItem(placement: workspace.pendingReviews.isEmpty ? .topBarTrailing : .topBarPinnedTrailing) {
                Button {
                    workspace.presentation = .work
                } label: {
                    Label(indicator.title, systemImage: indicator.icon)
                        .foregroundStyle(indicator.color)
                }
                .accessibilityHint("Show task activity")
            }
            .visibilityPriority(.high)
        }
    }
}
