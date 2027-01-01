import SwiftUI

struct SignInDock: View {
    @Environment(Workspace.self) private var workspace
    @State private var bottom = false
    @State private var leading = false

    var body: some View {
        let access = workspace.proxyAccess
        if access.minimized && access.client != nil && workspace.presentation == nil {
            GeometryReader { geometry in
                Button {
                    workspace.presentation = .proxySignIn
                } label: {
                    Label(access.completed ? String(localized: "Account connected") : String(localized: "Resume sign-in"),
                          systemImage: access.quotaBlocked ? "clock" : (access.completed ? "checkmark.circle.fill" : "person.badge.key"))
                        .labelStyle(.iconOnly)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .accessibilityHint("Reopen the proxy sign-in session")
                .contextMenu {
                    Button("Close", systemImage: "xmark", role: .destructive) { access.close() }
                }
                .position(x: leading ? 36 : max(36, geometry.size.width - 36),
                          y: bottom ? max(84, geometry.size.height - 158) : 84)
                .simultaneousGesture(DragGesture(minimumDistance: 12, coordinateSpace: .named("SignInDock"))
                    .onEnded { drag in
                        leading = drag.location.x < geometry.size.width / 2
                        bottom = drag.location.y > geometry.size.height / 2
                    })
            }
            .coordinateSpace(.named("SignInDock"))
        }
    }
}
