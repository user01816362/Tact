import SwiftUI

@main
struct TactApp: App {
    @State private var profiles: Profiles

    init() {
        let profiles = Profiles()
        _profiles = State(initialValue: profiles)
        OpenActivityIntent.open = { [weak profiles] in
            guard let workspace = profiles?.active else { return }
            if workspace.presentation == nil { workspace.tab = .activity }
        }
    }

    var body: some Scene {
        WindowGroup {
            WorkspaceView(profiles: profiles)
                .tint(Color.primary)
        }
    }
}
