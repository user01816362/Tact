import SwiftUI

struct StudioInstaller: View {
    @Environment(\.openURL) private var openURL
    @State private var installer: URL?
    @State private var checking = false
    @State private var message: String?
    @State private var confirm = false

    var body: some View {
        Section {
            if checking {
                ProgressView("Checking Studio release")
            } else if let installer {
                Button("Install Studio", systemImage: "arrow.down.app") { confirm = true }
                    .tactPrimaryAction()
                    .confirmationDialog("Open AltStore to install Studio?", isPresented: $confirm, titleVisibility: .visible) {
                        Button("Open AltStore") {
                            openURL(installer) { accepted in
                                if !accepted { message = String(localized: "AltStore is unavailable. Use the release downloads with your signing tool.") }
                            }
                        }
                    } message: {
                        Text("Studio replaces Tact when signed with the same app identifier. Back up your data first.")
                    }
            }
            if let message { Text(message).font(.footnote) }
            Button("Check for Studio", systemImage: "arrow.clockwise") { checking = true }
                .disabled(checking)
            Link(destination: StudioInstallation.release) {
                Label("Studio and compiler downloads", systemImage: "arrow.up.right.square")
            }
        } footer: {
            Text("AltStore downloads and signs the complete Studio app. The compiler is bundled with Studio. Project builds also require an SDK.")
        }
        .task(id: checking) {
            guard checking else { return }
            defer { checking = false }
            installer = nil
            message = nil
            do {
                let release = try await StudioRelease.fetch()
                try Task.checkCancellation()
                installer = release.installer
                if installer == nil { message = String(localized: "Studio is unavailable in this release.") }
            } catch {
                if !Task.isCancelled { message = error.localizedDescription }
            }
        }
    }
}
