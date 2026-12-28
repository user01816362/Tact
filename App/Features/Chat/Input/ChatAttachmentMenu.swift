import AVFoundation
import PhotosUI
import SwiftUI

struct ChatAttachmentMenu: View {
    @Environment(Workspace.self) private var workspace
    @Binding var text: String
    @Binding var busy: Bool
    let key: UUID
    let agent: Agent
    let dictate: () -> Void
    @State private var files = false
    @State private var camera = false
    @State private var library = false
    @State private var photos: [PhotosPickerItem] = []
    @State private var transfer: Task<Void, Never>?

    private var remaining: Int {
        guard workspace.data.provider(for: agent.id).selection?.allowsImages != false else { return 0 }
        return max(0, MessageAttachment.maximumImages - (workspace.images[key]?.count ?? 0))
    }

    var body: some View {
        Menu {
            Button("Choose file", systemImage: "doc") { files = true }
            Button("Photos", systemImage: "photo.on.rectangle") { library = true }
                .disabled(remaining == 0)
            Button("Camera", systemImage: "camera") {
                load {
                    guard await AVCaptureDevice.requestAccess(for: .video) else {
                        workspace.issue = String(localized: "Allow camera access in Settings to take a photo.")
                        return
                    }
                    if !Task.isCancelled { camera = true }
                }
            }
            .disabled(remaining == 0 || !UIImagePickerController.isSourceTypeAvailable(.camera))
            Divider()
            Button("Dictate", systemImage: "mic", action: dictate)
            Button("Plugins", systemImage: "puzzlepiece.extension") { workspace.presentation = .plugins(agent.id) }
            Button("Show commands", systemImage: "command") { text = "/" }
                .disabled(!text.isEmpty)
        } label: {
            if busy { ProgressView() }
            else { Label("Add attachment", systemImage: "plus") }
        }
        .menuStyle(.button)
        .disabled(busy)
        .fileImporter(isPresented: $files, allowedContentTypes: [.plainText, .sourceCode, .json, .pdf, .image]) { result in
            load {
                let file = try await MessageAttachment.read(result.get())
                try Task.checkCancellation()
                switch file {
                case .text(let content): text += content
                case .image(let data): try await append(UIImage(data: data))
                }
            }
        }
        .photosPicker(isPresented: $library, selection: $photos,
                      maxSelectionCount: max(1, remaining), matching: .images)
        .onChange(of: photos) {
            let selected = photos
            guard !selected.isEmpty else { return }
            photos.removeAll()
            load {
                for item in selected {
                    try Task.checkCancellation()
                    guard let data = try await item.loadTransferable(type: Data.self),
                          data.count <= 33_554_432 else { throw MessageAttachment.Failure.image }
                    try await append(UIImage(data: data))
                }
            }
        }
        .fullScreenCover(isPresented: $camera) {
            CameraCapture { image in
                camera = false
                if let image { load { try await append(image) } }
            }
            .ignoresSafeArea()
        }
        .onDisappear { transfer?.cancel() }
    }

    private func append(_ image: UIImage?) async throws {
        let data = try await MessageAttachment.jpeg(image)
        try Task.checkCancellation()
        guard remaining > 0 else { throw MessageAttachment.Failure.image }
        workspace.images[key, default: []].append(ImageAttachment(jpeg: data))
    }

    private func load(_ action: @escaping @MainActor () async throws -> Void) {
        guard !busy else { return }
        busy = true
        transfer = Task {
            defer {
                busy = false
                transfer = nil
            }
            do { try await action() }
            catch {
                if !Task.isCancelled && (error as? CocoaError)?.code != .userCancelled {
                    workspace.issue = error.localizedDescription
                }
            }
        }
    }
}
