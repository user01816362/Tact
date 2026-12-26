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

        VStack(spacing: 8) {
            MessageField(prompt: "Message", text: $workspace.draft)

            HStack(spacing: 14) {
                Button("Add attachment", systemImage: "plus") {
                    importing = true
                }
                .labelStyle(.iconOnly)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
                .buttonStyle(.borderless)
                .accessibilityHint("Attach a text, source, JSON, or PDF file")

                if let access = workspace.chatAgent.access, access != .off {
                    StatusLabel(
                        title: access.rawValue,
                        symbol: access == .automatic ? "bolt.fill" : "hand.raised",
                        tint: access == .automatic ? .orange : .secondary
                    )
                }

                Spacer(minLength: 8)

                RunAction(conversationID: workspace.selected, canSend: canSend, send: workspace.send)
            }
            .padding(.horizontal, 2)
        }
        .tactContentWidth(880)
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
