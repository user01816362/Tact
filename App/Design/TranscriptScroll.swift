import SwiftUI

extension View {
    func transcriptScroll() -> some View { modifier(TranscriptScroll()) }

    // Keep messages out of the controls without adding a bar-wide scroll edge effect.
    func chatComposer<Composer: View>(@ViewBuilder content: () -> Composer) -> some View {
        VStack(spacing: 0) {
            self
            content()
        }
    }

    // A scroll target layout also shifts the leading inset on short transcripts.
    // Address only the requested message, leaving the shared reader layout intact.
    func openMessage(_ id: UUID?, using reader: ScrollViewProxy) -> some View {
        task(id: id) {
            guard let id else { return }
            await Task.yield()
            if !Task.isCancelled { reader.scrollTo(id, anchor: .center) }
        }
    }
}

private struct TranscriptScroll: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var position = ScrollPosition(edge: .bottom)
    @State private var awayFromEnd = false

    func body(content: Content) -> some View {
        content
            .defaultScrollAnchor(.bottom, for: .initialOffset)
            .defaultScrollAnchor(awayFromEnd ? nil : .bottom, for: .sizeChanges)
            .scrollPosition($position)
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
