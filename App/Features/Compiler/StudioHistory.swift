import SwiftUI

struct StudioHistory: View {
    @Environment(Workspace.self) private var workspace

    var body: some View {
        List {
            ForEach(workspace.data.builds ?? []) { build in
                DisclosureGroup {
                    Text(verbatim: build.sdk)
                    Text(build.started, format: .dateTime)
                    if let failure = build.failure { Text(failure) }
                    Text(verbatim: build.id.uuidString).font(.caption.monospaced()).textSelection(.enabled)
                } label: {
                    Label(build.app ? "IPA" : "ARM64", systemImage: build.failure == nil ? "checkmark.circle" : "exclamationmark.circle")
                    if let end = build.finished {
                        Text(Duration.seconds(end.timeIntervalSince(build.started)), format: .units(allowed: [.minutes, .seconds]))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            Button("Clear history", role: .destructive) {
                let saved = workspace.data.builds
                workspace.data.builds = nil
                if !workspace.save() { workspace.data.builds = saved }
            }
        }
        .navigationTitle("Build history")
    }
}
