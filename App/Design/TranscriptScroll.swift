import SwiftUI

extension View {
    func transcriptScroll(focus: UUID? = nil) -> some View { modifier(TranscriptScroll(focus: focus)) }
}

private struct TranscriptScroll: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let focus: UUID?
    @State private var position = ScrollPosition(edge: .bottom)
    @State private var awayFromEnd = false

    func body(content: Content) -> some View {
        content
            .defaultScrollAnchor(.bottom, for: .initialOffset)
            .defaultScrollAnchor(awayFromEnd ? nil : .bottom, for: .sizeChanges)
            .scrollPosition($position)
            .task(id: focus) {
                guard let focus else { return }
                // Wait until the lazy stack has registered its message IDs.
                await Task.yield()
                if !Task.isCancelled { position.scrollTo(id: focus, anchor: .center) }
            }
            .onScrollGeometryChange(for: Bool.self) { geometry in
                geometry.contentSize.height - geometry.visibleRect.maxY > 72
            } action: { _, away in
                awayFromEnd = away
            }
            .overlay(alignment: .bottom) {
                if awayFromEnd {
                    Button("Jump to latest", systemImage: "arrow.down") {
                        withAnimation(reduceMotion ? nil : .snappy) { position.scrollTo(edge: .bottom) }
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .controlSize(.large)
                    .labelStyle(.iconOnly)
                    .padding(.bottom, 8)
                }
            }
    }
}
