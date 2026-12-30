import SwiftUI
import UniformTypeIdentifiers

struct LocalSpeechSection: View {
    @Environment(Workspace.self) private var workspace
    @State private var importing = false
    @State private var source: URL?
    let select: (Transcription) -> Void

    var body: some View {
        Section {
            ForEach(workspace.data.localModels ?? [], id: \.serviceID) { model in
                Button { select(model) } label: {
                    HStack {
                        Text(verbatim: model.model)
                        Spacer()
                        if workspace.data.transcription == model {
                            Image(systemName: "checkmark").accessibilityLabel("Selected")
                        }
                    }
                }
                .swipeActions(allowsFullSwipe: false) {
                    Button("Delete", role: .destructive) { remove(model) }
                }
            }
            if source != nil { ProgressView() }
            Button("Import speech model", systemImage: "square.and.arrow.down") { importing = true }
        } header: {
            Text("Local models")
        } footer: {
            Text("Import a trusted Core ML CTC model with 16 kHz audio input and token or logit output. Stop recording to transcribe offline. No audio is uploaded.")
        }
        .disabled(source != nil)
        .fileImporter(isPresented: $importing, allowedContentTypes: [UTType(filenameExtension: "mlmodel") ?? .data]) { result in
            do { source = try result.get() } catch { workspace.issue = error.localizedDescription }
        }
        .task(id: source) {
            guard let source else { return }
            defer { self.source = nil }
            do {
                let item = try await LocalSpeechModel.install(source, root: workspace.root)
                let saved = workspace.data.localModels
                if !Task.isCancelled { workspace.data.localModels = (saved ?? []) + [item] }
                if Task.isCancelled || !workspace.save() {
                    workspace.data.localModels = saved
                    if let id = item.serviceID { try? FileManager.default.removeItem(at: LocalSpeechModel.location(workspace.root, id)) }
                }
            } catch {
                if !Task.isCancelled { workspace.issue = String(localized: "Could not import this model. Check the file and speech model format.") }
            }
        }
    }

    private func remove(_ model: Transcription) {
        guard let id = model.serviceID else { return }
        let old = workspace.data.localModels
        let selected = workspace.data.transcription
        workspace.data.localModels?.removeAll { $0 == model }
        if selected == model { workspace.data.transcription = nil }
        guard workspace.save() else {
            workspace.data.localModels = old
            workspace.data.transcription = selected
            return
        }
        do { try FileManager.default.removeItem(at: LocalSpeechModel.location(workspace.root, id)) }
        catch { workspace.issue = error.localizedDescription }
    }
}
