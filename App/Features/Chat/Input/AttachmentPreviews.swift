import SwiftUI

struct AttachmentPreviews: View {
    @Environment(Workspace.self) private var workspace
    let key: UUID

    var body: some View {
        if let images = workspace.images[key], !images.isEmpty {
            HStack(spacing: 10) {
                ForEach(images, id: \.id) { image in
                    if let bitmap = UIImage(data: image.jpeg) {
                        Image(uiImage: bitmap)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 68, height: 68)
                            .clipShape(.rect(cornerRadius: 14))
                            .accessibilityHidden(true)
                            .overlay(alignment: .topTrailing) {
                                Button("Remove image", systemImage: "xmark.circle.fill") {
                                    workspace.images[key]?.removeAll { $0.id == image.id }
                                    if workspace.images[key]?.isEmpty == true { workspace.images[key] = nil }
                                }
                                .labelStyle(.iconOnly)
                                .font(.title2)
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(.white, .black.opacity(0.7))
                                .frame(width: 44, height: 44, alignment: .topTrailing)
                            }
                    }
                }
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
