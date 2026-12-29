#if !os(watchOS)
import SwiftUI
import VentusGraph

struct WindStrengthArrow: View {
    let direction: Double
    let knots: Double?

    @ScaledMetric(relativeTo: .body) private var scale: CGFloat = 1
    var size: CGFloat = 22
    var maximumSize: CGFloat = .infinity

    var body: some View {
        let shape = WindArrowShape(strength: WindStrength(knots: knots ?? 0))
        shape
            .fill(knots.map { ForecastGraphScale.color(for: $0, in: ForecastGraphScale.windKnots) } ?? .clear)
            .overlay { shape.stroke(.primary.opacity(0.7), style: StrokeStyle(lineWidth: max(0.75, size / 24), lineJoin: .round)) }
            .rotationEffect(.degrees(direction + 180))
            .frame(width: min(size * scale, maximumSize), height: min(size * scale, maximumSize))
            .accessibilityLabel("\(Int(direction.rounded()))°")
    }
}

struct WindArrowShape: Shape {
    let strength: WindStrength

    private var shaft: CGFloat { [0.10, 0.20, 0.32, 0.44][strength.rawValue] }
    private var head: CGFloat { [0.46, 0.58, 0.72, 0.86][strength.rawValue] }

    func path(in rect: CGRect) -> Path {
        let side = min(rect.width, rect.height)
        let neck = rect.midY - side * 0.04
        let top = rect.midY - side * 0.46
        let bottom = rect.midY + side * 0.46
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: top))
        path.addLine(to: CGPoint(x: rect.midX + side * head / 2, y: neck))
        path.addLine(to: CGPoint(x: rect.midX + side * shaft / 2, y: neck))
        path.addLine(to: CGPoint(x: rect.midX + side * shaft / 2, y: bottom))
        path.addLine(to: CGPoint(x: rect.midX - side * shaft / 2, y: bottom))
        path.addLine(to: CGPoint(x: rect.midX - side * shaft / 2, y: neck))
        path.addLine(to: CGPoint(x: rect.midX - side * head / 2, y: neck))
        path.closeSubpath()
        return path
    }
}

#Preview("Wind strength") {
    HStack(spacing: 16) {
        ForEach([4.0, 12, 20, 32], id: \.self) { WindStrengthArrow(direction: 302, knots: $0) }
    }
    .padding()
}
#endif
