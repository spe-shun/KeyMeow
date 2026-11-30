import AppKit

enum StatusIcon {
    static let active = make(paused: false)
    static let paused = make(paused: true)

    private static func make(paused: Bool) -> NSImage {
        let image = NSImage(size: NSSize(width: 22, height: 18), flipped: false) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.setFillColor(NSColor.black.cgColor)
            context.setStrokeColor(NSColor.black.cgColor)
            context.setLineCap(.round)
            context.setLineWidth(1.45)

            // Only the leading corners of the two rear keycaps peek out.
            for x in [CGFloat(1), 4] {
                context.move(to: CGPoint(x: x + 1.6, y: 13.7))
                context.addQuadCurve(to: CGPoint(x: x, y: 11.2), control: CGPoint(x: x, y: 13))
                context.addLine(to: CGPoint(x: x, y: 6.8))
                context.addQuadCurve(to: CGPoint(x: x + 1.6, y: 4.3), control: CGPoint(x: x, y: 5))
                context.strokePath()
            }

            let face = CGRect(x: 6.8, y: 2.5, width: 14.2, height: 13)
            context.addPath(CGPath(roundedRect: face, cornerWidth: 3, cornerHeight: 3, transform: nil))
            if paused {
                for x in [CGFloat(11), 15] {
                    context.addPath(CGPath(roundedRect: CGRect(x: x, y: 6, width: 1.8, height: 6),
                                           cornerWidth: 0.7, cornerHeight: 0.7, transform: nil))
                }
            } else {
                context.move(to: CGPoint(x: 18, y: 12.1))
                context.addLine(to: CGPoint(x: 18, y: 9.3))
                context.addQuadCurve(to: CGPoint(x: 15.8, y: 7.4), control: CGPoint(x: 18, y: 7.4))
                context.addLine(to: CGPoint(x: 12.3, y: 7.4))
                context.addLine(to: CGPoint(x: 13.5, y: 6.2))
                context.addLine(to: CGPoint(x: 12.5, y: 5.2))
                context.addLine(to: CGPoint(x: 9.5, y: 8.2))
                context.addLine(to: CGPoint(x: 12.5, y: 11.2))
                context.addLine(to: CGPoint(x: 13.5, y: 10.2))
                context.addLine(to: CGPoint(x: 12.3, y: 9))
                context.addLine(to: CGPoint(x: 15.8, y: 9))
                context.addQuadCurve(to: CGPoint(x: 16.4, y: 9.6), control: CGPoint(x: 16.4, y: 9))
                context.addLine(to: CGPoint(x: 16.4, y: 12.1))
                context.closePath()
            }
            context.drawPath(using: .eoFill)
            return true
        }
        image.isTemplate = true
        return image
    }
}
