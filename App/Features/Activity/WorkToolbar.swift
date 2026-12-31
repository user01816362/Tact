import SwiftUI

extension Profiles {
    // Only one trailing item may be pinned. Pending decisions take precedence.
    var primaryActionPlacement: ToolbarItemPlacement {
        approvalCount == 0 ? .topBarPinnedTrailing : .topBarTrailing
    }
}

struct WorkToolbar: ToolbarContent {
    @Environment(Profiles.self) private var profiles
    @Environment(Workspace.self) private var workspace

    private var indicator: (title: String, icon: String, color: Color)? {
        if profiles.approvalCount > 0 {
            return (String(localized: "Approval needed"), "exclamationmark.circle.fill", .orange)
        }
        if profiles.working {
            return (String(localized: "In progress"), "arrow.triangle.2.circlepath", .primary)
        }
        guard let latest = profiles.latestReceipt else {
            if profiles.workspaces.contains(where: { !$0.hostSnapshots.isEmpty }) {
                return (String(localized: "Host jobs"), "desktopcomputer", .primary)
            }
            return nil
        }
        let title = DisplayText.label(latest.status)
        switch latest.status {
        case "Completed": return (title, "checkmark.circle.fill", .green)
        case "Stopped", "Interrupted": return (title, "stop.circle", .secondary)
        default: return (title, "exclamationmark.triangle.fill", .red)
        }
    }

    var body: some ToolbarContent {
        if let indicator {
            ToolbarItem(placement: profiles.approvalCount == 0 ? .topBarTrailing : .topBarPinnedTrailing) {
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
