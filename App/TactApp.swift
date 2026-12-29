import SwiftUI

@main
struct TactApp: App {
    @State private var profiles = Profiles()

    var body: some Scene {
        WindowGroup {
            WorkspaceView(profiles: profiles)
                .tint(Color.primary)
        }
    }
}
