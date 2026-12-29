import Foundation

extension Workspace {
    var attachments: URL { root.appending(path: "Attachments", directoryHint: .isDirectory) }

    func storeImages(_ items: [ImageAttachment], provider: Provider) -> Bool {
        guard !items.isEmpty else { return true }
        guard items.count <= 3, provider.selectedModel?.allowsImages != false else {
            issue = String(localized: "Select a model that accepts images or remove the photos.")
            return false
        }
        do {
            try FileManager.default.createDirectory(at: attachments, withIntermediateDirectories: true)
            for item in items {
                try item.jpeg.write(to: attachments.appending(path: item.id.uuidString + ".jpg"),
                                    options: [.atomic, .completeFileProtection])
            }
            return true
        } catch {
            issue = error.localizedDescription
            cleanImages()
            return false
        }
    }

    func loadImages(_ turn: Turn) -> [ImageAttachment]? {
        loadPhotos(turn.imageIDs ?? [])
    }

    func loadPhotos(_ ids: [UUID]) -> [ImageAttachment]? {
        do {
            return try ids.map { id in
                let url = attachments.appending(path: id.uuidString + ".jpg")
                return ImageAttachment(id: id, jpeg: try Data(contentsOf: url))
            }
        } catch {
            issue = String(localized: "A photo in this message is unavailable.")
            return nil
        }
    }

    // Copies in other branches share the original files. Only collect after the archive commits.
    func cleanImages() {
        var kept = Set(data.chats.flatMap { $0.turns.flatMap { $0.imageIDs ?? [] } })
        for chat in data.chats {
            for item in chat.followUps ?? [] { kept.formUnion(item.photos) }
        }
        let files = try? FileManager.default.contentsOfDirectory(at: attachments, includingPropertiesForKeys: nil)
        for file in files ?? [] where file.pathExtension == "jpg" {
            if let id = UUID(uuidString: file.deletingPathExtension().lastPathComponent), !kept.contains(id) {
                do { try FileManager.default.removeItem(at: file) }
                catch { issue = error.localizedDescription }
            }
        }
    }
}
