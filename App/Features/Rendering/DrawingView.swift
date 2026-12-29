import SwiftUI

struct DrawingView: View {
    let drawing: ReplyDrawing
    @State private var exported: Image?

    var body: some View {
        VStack(alignment: .leading) {
            Text(verbatim: drawing.title).font(.headline)
            GeometryReader { proxy in
                board.scaleEffect(proxy.size.width / 600, anchor: .topLeading)
            }
            .aspectRatio(1.5, contentMode: .fit)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: drawing.parts.compactMap(\.text).joined(separator: ", ")))
            if let exported {
                ShareLink(item: exported, preview: SharePreview(drawing.title, image: exported)) {
                    Label("Share drawing", systemImage: "square.and.arrow.up")
                }
            } else {
                Button("Prepare image", systemImage: "photo") {
                    let renderer = ImageRenderer(content: board.environment(\.colorScheme, .light))
                    renderer.scale = 2
                    if let image = renderer.uiImage { exported = Image(uiImage: image) }
                }
            }
        }
    }

    private var board: some View {
        Canvas { context, _ in
            let palette: [Color] = [.primary, .blue, .green, .orange, .purple]
            for part in drawing.parts {
                let x = CGFloat(part.x), y = CGFloat(part.y)
                let w = CGFloat(part.w ?? 0), h = CGFloat(part.h ?? 0)
                let frame = CGRect(x: x, y: y, width: w, height: h)
                let color = palette[part.ink ?? 0]
                if part.shape == .line {
                    var path = Path()
                    path.move(to: CGPoint(x: x, y: y))
                    path.addLine(to: CGPoint(x: x + w, y: y + h))
                    context.stroke(path, with: .color(color), lineWidth: 2)
                    continue
                }
                if part.shape != .label {
                    let path = part.shape == .ellipse ? Path(ellipseIn: frame) : Path(roundedRect: frame, cornerRadius: 12)
                    context.fill(path, with: .color(color.opacity(0.09)))
                    context.stroke(path, with: .color(color), lineWidth: 2)
                }
                if let text = part.text {
                    context.draw(Text(verbatim: text).font(.system(size: 17, weight: .medium)),
                                 at: CGPoint(x: frame.midX, y: frame.midY))
                }
            }
        }
        .frame(width: 600, height: 400)
        .background(.background)
    }
}
