import AppKit
import QuartzCore

/// The wrapper owns the lifetime animation; its face can change emphasis independently.
final class KeycapLayer {
    static let height: CGFloat = 55
    private static let titleFont = NSFont.systemFont(ofSize: 27, weight: .medium)
    private static let countFont = NSFont.monospacedDigitSystemFont(ofSize: 14, weight: .medium)

    let layer = CALayer()
    let label: String
    let born: CFTimeInterval
    var lastPress: CFTimeInterval
    private(set) var count = 1
    private let face = CALayer()
    private let title = CATextLayer()
    private let badge = CATextLayer()
    private let groove = CALayer()
    private let titleWidth: CGFloat
    private var badgeWidth: CGFloat = 0
    private var lastStyle: (depth: Int, opacity: CGFloat)?

    init(label: String, now: CFTimeInterval) {
        self.label = label
        born = now
        lastPress = now
        titleWidth = ceil((label as NSString).size(withAttributes: [.font: Self.titleFont]).width)
        layer.anchorPoint = .zero
        layer.addSublayer(face)
        face.cornerRadius = 13
        face.cornerCurve = .continuous
        face.borderWidth = 1
        face.borderColor = NSColor.white.withAlphaComponent(0.56).cgColor
        face.shadowColor = NSColor(srgbRed: 0, green: 0.06, blue: 0.08, alpha: 1).cgColor
        face.shadowRadius = 5
        face.shadowOpacity = 0.27
        face.shadowOffset = CGSize(width: 0, height: -3)

        for (textLayer, font) in [(title, Self.titleFont), (badge, Self.countFont)] {
            textLayer.font = font
            textLayer.fontSize = font.pointSize
            textLayer.alignmentMode = .center
            textLayer.truncationMode = .end
            face.addSublayer(textLayer)
        }
        title.string = label
        badge.isHidden = true
        face.addSublayer(groove)
    }

    var idealWidth: CGFloat { max(60, titleWidth + badgeWidth + 32) }

    func increment(at now: CFTimeInterval) {
        count += 1
        lastPress = now
        let string = "×\(count)"
        badge.string = string
        badge.isHidden = false
        badgeWidth = ceil((string as NSString).size(withAttributes: [.font: Self.countFont]).width) + 16
    }

    func size(width: CGFloat, scale: CGFloat) {
        let bounds = CGRect(x: 0, y: 0, width: width, height: Self.height)
        layer.bounds = bounds
        face.frame = bounds
        face.shadowPath = CGPath(roundedRect: bounds, cornerWidth: 13, cornerHeight: 13, transform: nil)
        title.contentsScale = scale
        badge.contentsScale = scale
        let titleHeight = ceil(Self.titleFont.ascender - Self.titleFont.descender + Self.titleFont.leading)
        title.frame = CGRect(x: 8, y: round((Self.height - titleHeight) / 2), width: max(0, width - badgeWidth - 16), height: titleHeight)
        let badgeHeight = ceil(Self.countFont.ascender - Self.countFont.descender + Self.countFont.leading)
        badge.frame = CGRect(x: width - badgeWidth - 5, y: round((Self.height - badgeHeight) / 2),
                             width: badgeWidth, height: badgeHeight)
        groove.frame = CGRect(x: 12, y: 3, width: max(0, width - 24), height: 1)
    }

    func style(depth: Int, opacity: CGFloat) {
        if let previous = lastStyle, previous.depth == depth && previous.opacity == opacity { return }
        let animate = lastStyle != nil
        lastStyle = (depth, opacity)
        let latest = depth == 0
        let fill = latest
            ? NSColor(srgbRed: 0.988, green: 0.961, blue: 0.859, alpha: opacity)
            : NSColor(srgbRed: 0.067, green: 0.125, blue: 0.141, alpha: opacity)
        let ink = latest
            ? NSColor(srgbRed: 0.090, green: 0.161, blue: 0.165, alpha: 1)
            : NSColor(srgbRed: 0.992, green: 0.988, blue: 0.949, alpha: 1)
        CATransaction.begin()
        CATransaction.setDisableActions(!animate)
        CATransaction.setAnimationDuration(0.16)
        face.backgroundColor = fill.cgColor
        face.opacity = Float(1 - min(0.35, Double(depth) * 0.105))
        title.foregroundColor = ink.cgColor
        badge.foregroundColor = ink.cgColor
        groove.backgroundColor = (latest ? NSColor.black : NSColor.white).withAlphaComponent(0.20).cgColor
        CATransaction.commit()
    }

    /// A single compositor animation covers entrance, hold and expiry.
    func fade(age: TimeInterval, lifetime: TimeInterval) {
        let remaining = lifetime - age
        guard remaining > 0 else { return }
        let fadeIn = min(0.14, lifetime / 3)
        let fadeOut = min(0.45, lifetime / 3)
        let knots = [age] + [fadeIn, lifetime - fadeOut].filter { $0 > age } + [lifetime]
        let animation = CAKeyframeAnimation(keyPath: "opacity")
        animation.keyTimes = knots.map { NSNumber(value: ($0 - age) / remaining) }
        animation.values = knots.map { min(1, max(0, min($0 / fadeIn, (lifetime - $0) / fadeOut))) }
        animation.duration = remaining
        layer.opacity = 0
        layer.add(animation, forKey: "lifetime")
    }

    func move(to baseX: CGFloat, initialX: CGFloat, now: CFTimeInterval, lifetime: TimeInterval, reduceMotion: Bool) {
        let age = max(0, now - born)
        let remaining = lifetime - age
        guard remaining > 0 else { return }
        layer.position.y = 9
        if reduceMotion {
            layer.removeAnimation(forKey: "slide")
            layer.position.x = baseX
            return
        }
        let fadeOut = min(0.45, lifetime / 3)
        func x(at time: TimeInterval) -> CGFloat {
            baseX - 8 * time - 18 * max(0, (time - (lifetime - fadeOut)) / fadeOut)
        }
        let settle = min(age + 0.22, lifetime)
        let knots = [age] + [settle, lifetime - fadeOut].filter { $0 > age && $0 < lifetime }.sorted()
        var times = [age]
        for time in knots.dropFirst() where time > times.last! { times.append(time) }
        times.append(lifetime)
        let slide = CAKeyframeAnimation(keyPath: "position.x")
        slide.duration = remaining
        slide.keyTimes = times.map { NSNumber(value: ($0 - age) / remaining) }
        slide.values = [initialX] + times.dropFirst().map(x(at:))
        slide.timingFunctions = (1..<times.count).map { CAMediaTimingFunction(name: $0 == 1 ? .easeOut : .linear) }
        layer.position.x = x(at: lifetime)
        layer.add(slide, forKey: "slide")
    }
}
