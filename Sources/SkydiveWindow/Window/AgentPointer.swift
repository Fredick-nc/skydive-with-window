import AppKit

/// The agent's pointer, in the orange of the app's icon so that nobody takes it for their own. macOS only updates
/// the one in the picture when its shape changes, not when it moves.
enum AgentPointer {
    /// The tip is at the layer's position.
    static func makeLayer() -> CALayer {
        let outline = [(0, 0), (0, -22), (5, -17.5), (8.5, -25.5), (12, -24), (8.5, -16), (15.5, -16)]
        let path = CGMutablePath()
        path.addLines(between: outline.map { CGPoint(x: $0.0, y: $0.1) })
        path.closeSubpath()

        let layer = CAShapeLayer()
        layer.path = path
        layer.fillColor = CGColor(srgbRed: 1, green: 0.48, blue: 0.27, alpha: 1)
        layer.strokeColor = .white
        layer.lineWidth = 1.5
        layer.lineJoin = .round
        layer.shadowOpacity = 0.4
        layer.shadowRadius = 2
        layer.shadowOffset = CGSize(width: 0, height: -1)
        return layer
    }
}
