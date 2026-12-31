import SwiftUI

// The two contours follow the split T in the app icon. Never mirror the mark in RTL.
private struct TactMark: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + rect.width * x, y: rect.minY + rect.height * y)
        }
        path.move(to: point(0, 0))
        path.addLine(to: point(0.80, 0))
        path.addLine(to: point(0.67, 0.24))
        path.addLine(to: point(0.62, 0.24))
        path.addLine(to: point(0.62, 0.82))
        path.addLine(to: point(0.37, 1))
        path.addLine(to: point(0.37, 0.24))
        path.addLine(to: point(0, 0.24))
        path.closeSubpath()
        path.move(to: point(0.83, 0))
        path.addLine(to: point(1, 0))
        path.addLine(to: point(0.93, 0.24))
        path.addLine(to: point(0.70, 0.24))
        path.closeSubpath()
        return path
    }
}

struct TactBrand: View {
    @Environment(\.colorScheme) private var scheme
    @ScaledMetric(relativeTo: .title) private var size: CGFloat = 34

    var body: some View {
        HStack(spacing: 10) {
            TactMark()
                .fill(scheme == .dark ? Color(red: 0.54, green: 0.64, blue: 1) : Color(red: 0.08, green: 0.12, blue: 0.92))
                .frame(width: size, height: size * 0.94)
                .accessibilityHidden(true)
            Text(verbatim: "Tact").font(.title.bold()).tracking(-0.6)
        }
        .accessibilityAddTraits(.isHeader)
    }
}
