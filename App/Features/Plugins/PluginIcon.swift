import SwiftUI

struct PluginIcon: View {
    let address: URL?
    var publisher: String?
    @State private var icon: UIImage?

    var body: some View {
        Group {
            if let icon {
                Image(uiImage: icon).resizable().scaledToFit()
            } else if let publisher, let name = publisher.split(separator: "/").last, !name.isEmpty {
                Text(verbatim: String(name.prefix(2)).uppercased())
                    .font(.caption.bold()).minimumScaleFactor(0.6).lineLimit(1)
                    .frame(width: 28, height: 28).background(.quaternary, in: RoundedRectangle(cornerRadius: 7))
            } else {
                Image(systemName: "puzzlepiece.extension")
            }
        }
        .frame(width: 28, height: 28)
        .accessibilityHidden(true)
        .task(id: address) {
            icon = nil
            guard let address, PluginDirectory.iconURL(address.absoluteString) == address else { return }
            do {
                let (bytes, response) = try await NetworkClient.open(URLRequest(url: address), observe: nil)
                defer { bytes.task.cancel() }
                let limit = 256 * 1024
                guard response.expectedContentLength <= limit,
                      ["image/png", "image/jpeg", "image/webp"].contains(response.mimeType ?? "") else { return }
                var data = Data()
                for try await byte in bytes {
                    guard data.count < limit else { return }
                    data.append(byte)
                }
                guard !Task.isCancelled, let image = UIImage(data: data),
                      image.size.width <= 1024, image.size.height <= 1024 else { return }
                icon = image
            } catch {
                // A missing mark must never block discovery.
            }
        }
    }
}
