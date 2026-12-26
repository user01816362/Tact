import SwiftUI
import UniformTypeIdentifiers
import PDFKit

struct ChatComposer: View {
    @Environment(Workspace.self) private var workspace
    @State private var importing = false

    private var canSend: Bool {
        !workspace.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        @Bindable var workspace = workspace

        VStack(spacing: 0) {
            TextField("Message", text: $workspace.draft, axis: .vertical)
                .font(.body)
                .lineLimit(1...8)
                .textFieldStyle(.plain)
                .padding(.horizontal, 4)
                .padding(.vertical, 5)
                .accessibilityLabel("Message")

            Divider()
                .padding(.top, 8)

            HStack(spacing: 14) {
                Button("Add attachment", systemImage: "plus") {
                    importing = true
                }
                .labelStyle(.titleAndIcon)
                .buttonStyle(.borderless)

                if let access = workspace.chat?.agent.access, access != .off {
                    StatusLabel(
                        title: access.rawValue,
                        symbol: access == .automatic ? "bolt.fill" : "hand.raised",
                        tint: access == .automatic ? .orange : .secondary
                    )
                    .lineLimit(1)
                }

                Spacer(minLength: 8)

                if workspace.running != nil {
                    Button("Stop response", systemImage: "stop.fill") {
                        workspace.stop()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.regular)
                } else {
                    Button("Send", systemImage: "arrow.up") {
                        workspace.send()
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.circle)
                    .controlSize(.large)
                    .disabled(!canSend)
                    .accessibilityHint("Send this message")
                }
            }
            .padding(.top, 9)
        }
        .padding(13)
        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 22))
        .overlay {
            RoundedRectangle(cornerRadius: 22)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        }
        .tactContentWidth(920)
        .fileImporter(isPresented: $importing, allowedContentTypes: [.plainText, .sourceCode, .json, .pdf]) { result in
            do {
                let url = try result.get()
                guard url.startAccessingSecurityScopedResource() else { throw CocoaError(.fileReadNoPermission) }
                defer { url.stopAccessingSecurityScopedResource() }
                guard let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size <= 4_194_304 else {
                    workspace.issue = "Choose a file smaller than 4 MB."
                    return
                }
                let content: String
                if url.pathExtension.lowercased() == "pdf" {
                    content = PDFDocument(url: url)?.string ?? ""
                } else {
                    content = try String(contentsOf: url, encoding: .utf8)
                }
                guard (1...64000).contains(content.utf8.count) else {
                    workspace.issue = "Choose a document with selectable text up to 64 KB."
                    return
                }
                workspace.draft += "\n\n[\(url.lastPathComponent)]\n\(content)"
            } catch {
                workspace.issue = error.localizedDescription
            }
        }
    }
}
