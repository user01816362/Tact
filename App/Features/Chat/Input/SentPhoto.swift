import SwiftUI

struct SentPhoto: View {
    let url: URL
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image { Image(uiImage: image).resizable().scaledToFill() }
            else { Image(systemName: "photo") }
        }
        .frame(width: 80, height: 80)
        .clipShape(.rect(cornerRadius: 14))
        .accessibilityLabel("Photo")
        .task(id: url) {
            image = await UIImage(contentsOfFile: url.path)?.byPreparingThumbnail(ofSize: CGSize(width: 240, height: 240))
        }
    }
}
