import AppKit
import QuartzCore

// The champagne face and earthen sidewall come from the app icon.
private enum Porcelain {
    static let glaze = color(0xfff1d5)
    static let champagne = color(0xecd6af)
    static let honey = color(0xdfc196)
    static let ochre = color(0xb69871)
    static let bronze = color(0x977a56)
    static let cocoa = color(0x5b4e42)
    static let ink = color(0x362c25)

    private static func color(_ rgb: UInt32) -> NSColor {
        NSColor(srgbRed: CGFloat((rgb >> 16) & 255) / 255,
                green: CGFloat((rgb >> 8) & 255) / 255,
                blue: CGFloat(rgb & 255) / 255, alpha: 1)
    }
}

private final class KeycapView: NSView {
    var appearanceChanged: (() -> Void)?

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        appearanceChanged?()
    }
}

/// One layer-backed AppKit view moves and fades both the material and its single set of glyphs.
final class KeycapLayer {
    private static let faceHeight: CGFloat = 55
    private static let plateOffset: CGFloat = 4
    private static let badgeHeight: CGFloat = 18
    static let height = faceHeight + 2 * plateOffset + 6
    private static let titleFont = NSFont.systemFont(ofSize: 27, weight: .medium)
    private static let countFont = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .semibold)

    private let host = KeycapView()
    var view: NSView { host }
    var layer: CALayer { host.layer! }
    private let foreground = NSView()
    private var material: NSView?
    private let backingPlates = [CAShapeLayer(), CAShapeLayer()]
    private let glazeGradient = CAGradientLayer()
    private let inset = CALayer()
    let label: String
    let born: CFTimeInterval
    var lastPress: CFTimeInterval
    private(set) var count = 1
    private let face = CALayer()
    private let title = CATextLayer()
    private let badgePill = CALayer()
    private let badge = CATextLayer()
    private let groove = CALayer()
    private let titleWidth: CGFloat
    private var badgeWidth: CGFloat = 0
    private var lastStyle: (depth: Int, opacity: CGFloat, theme: RibbonTheme, appearance: NSAppearance.Name)?

    init(label: String, now: CFTimeInterval, theme: RibbonTheme) {
        self.label = label
        born = now
        lastPress = now
        titleWidth = ceil((label as NSString).size(withAttributes: [.font: Self.titleFont]).width)
        host.wantsLayer = true
        for (index, plate) in backingPlates.enumerated() {
            plate.zPosition = -CGFloat(index + 1)
            plate.isHidden = true
            layer.addSublayer(plate)
        }
        foreground.layer = face
        foreground.wantsLayer = true
        host.addSubview(foreground)
        face.shadowOffset = CGSize(width: 0, height: -3)
        glazeGradient.startPoint = CGPoint(x: 0.5, y: 1)
        glazeGradient.endPoint = CGPoint(x: 0.5, y: 0)
        face.addSublayer(glazeGradient)
        inset.cornerRadius = 5
        inset.borderWidth = 1
        face.addSublayer(inset)
        badgePill.zPosition = 1
        badgePill.cornerRadius = Self.badgeHeight / 2
        badgePill.isHidden = true
        layer.addSublayer(badgePill)
        badgePill.addSublayer(badge)
        face.addSublayer(title)
        for (textLayer, font) in [(title, Self.titleFont), (badge, Self.countFont)] {
            textLayer.font = font
            textLayer.fontSize = font.pointSize
            textLayer.alignmentMode = .center
            textLayer.truncationMode = .end
            textLayer.shadowOffset = .zero
            textLayer.shadowRadius = 1
        }
        title.string = label
        face.addSublayer(groove)
        style(depth: 0, opacity: 0.70, theme: theme)
        host.appearanceChanged = { [weak self] in
            if let self, let style = self.lastStyle {
                self.style(depth: style.depth, opacity: style.opacity, theme: style.theme)
            }
        }
    }

    private var stackWidth: CGFloat { CGFloat(min(count - 1, backingPlates.count)) * Self.plateOffset }
    var minimumWidth: CGFloat { stackWidth + max(60, badgeWidth + 8) }
    var idealWidth: CGFloat { max(minimumWidth, stackWidth + titleWidth + 32) }

    func increment(at now: CFTimeInterval) {
        count += 1
        lastPress = now
        let string = String(count)
        badge.string = string
        badgePill.isHidden = false
        let textWidth = ceil((string as NSString).size(withAttributes: [.font: Self.countFont]).width)
        badgeWidth = max(Self.badgeHeight, textWidth + 8)
        layoutBadge()
    }

    func size(width: CGFloat, scale: CGFloat) {
        host.setFrameSize(CGSize(width: width, height: Self.height))
        foreground.frame = CGRect(x: stackWidth, y: 2 * Self.plateOffset,
                                  width: max(0, width - stackWidth), height: Self.faceHeight)
        if let material { material.frame = material.frame(forAlignmentRect: foreground.frame) }
        let bounds = foreground.bounds
        glazeGradient.frame = bounds.insetBy(dx: 1, dy: 1)
        inset.frame = bounds.insetBy(dx: 2, dy: 2).offsetBy(dx: 0, dy: 0.5)
        let radius = face.cornerRadius
        face.shadowPath = CGPath(roundedRect: bounds, cornerWidth: radius, cornerHeight: radius, transform: nil)
        var plateRect = foreground.frame.insetBy(dx: 0.5, dy: 0.5)
        var coveringPath = CGPath(roundedRect: plateRect, cornerWidth: radius, cornerHeight: radius, transform: nil)
        for (index, plate) in backingPlates.enumerated() {
            plate.isHidden = index >= count - 1
            guard !plate.isHidden else { continue }
            plateRect = plateRect.offsetBy(dx: -Self.plateOffset, dy: -Self.plateOffset)
            let path = CGPath(roundedRect: plateRect, cornerWidth: radius, cornerHeight: radius, transform: nil)
            plate.frame = host.bounds
            plate.contentsScale = scale
            // Draw only the exposed rim so the desktop stays visible through translucent faces.
            plate.path = path.subtracting(coveringPath)
            coveringPath = path
        }
        title.contentsScale = scale
        badge.contentsScale = scale
        let titleHeight = ceil(Self.titleFont.ascender - Self.titleFont.descender + Self.titleFont.leading)
        title.frame = CGRect(x: 8, y: round((bounds.height - titleHeight) / 2),
                             width: max(0, bounds.width - 16), height: titleHeight)
        groove.frame = CGRect(x: 12, y: 3, width: max(0, bounds.width - 24), height: 1)
        layoutBadge()
    }

    private func layoutBadge() {
        badgePill.frame = CGRect(x: foreground.frame.maxX - badgeWidth - 2,
                                 y: Self.height - Self.badgeHeight, width: badgeWidth, height: Self.badgeHeight)
        let textHeight = ceil(Self.countFont.ascender - Self.countFont.descender + Self.countFont.leading)
        badge.frame = CGRect(x: 0, y: round((Self.badgeHeight - textHeight) / 2),
                             width: badgeWidth, height: textHeight)
    }

    func style(depth: Int, opacity: CGFloat, theme: RibbonTheme) {
        let appearance = host.effectiveAppearance
        if let lastStyle, lastStyle == (depth, opacity, theme, appearance.name) { return }
        let sameTheme = lastStyle?.theme == theme
        lastStyle = (depth, opacity, theme, appearance.name)
        if !sameTheme {
            material?.removeFromSuperview()
            switch theme {
            case .original:
                material = nil
            case .glass:
                material = makeGlass()
            case .classic:
                let button = NSButton(frame: .zero)
                button.bezelStyle = .flexiblePush
                button.title = ""
                button.focusRingType = .none
                button.setAccessibilityElement(false)
                material = button
            }
            if let material {
                material.frame = material.frame(forAlignmentRect: foreground.frame)
                host.addSubview(material, positioned: .below, relativeTo: foreground)
            }
        }

        let latest = depth == 0
        let surfaceAlpha = opacity * (1 - min(0.24, CGFloat(depth) * 0.065))
        CATransaction.begin()
        CATransaction.setDisableActions(!sameTheme)
        CATransaction.setAnimationDuration(0.16)
        defer { CATransaction.commit() }
        face.cornerRadius = theme == .classic ? 7 : 13
        face.cornerCurve = .continuous
        glazeGradient.isHidden = theme != .original
        inset.isHidden = theme != .original
        groove.isHidden = theme != .original
        material?.alphaValue = surfaceAlpha

        appearance.performAsCurrentDrawingAppearance {
            let ink: NSColor
            let halo: NSColor
            let plateColors: [NSColor]
            let plateEdge: NSColor
            let badgeFill: NSColor
            let badgeInk: NSColor
            if theme == .original {
                let stops = latest ? [Porcelain.champagne, Porcelain.honey] : [Porcelain.cocoa, Porcelain.ink]
                glazeGradient.cornerRadius = face.cornerRadius - 1
                glazeGradient.colors = stops.map { $0.withAlphaComponent(surfaceAlpha).cgColor }
                inset.cornerRadius = face.cornerRadius - 2
                inset.borderColor = Porcelain.glaze.withAlphaComponent(0.48 * surfaceAlpha).cgColor
                groove.backgroundColor = Porcelain.bronze.withAlphaComponent(0.56 * surfaceAlpha).cgColor
                face.borderWidth = 1
                face.borderColor = Porcelain.bronze.withAlphaComponent(surfaceAlpha).cgColor
                face.shadowColor = Porcelain.ink.cgColor
                face.shadowOpacity = Float(0.22 * surfaceAlpha)
                face.shadowRadius = 4
                ink = latest ? Porcelain.ink : Porcelain.glaze
                halo = latest ? Porcelain.glaze : Porcelain.ink
                plateColors = latest ? [Porcelain.ochre, Porcelain.bronze] : [Porcelain.cocoa, Porcelain.ink]
                plateEdge = Porcelain.ink.withAlphaComponent(0.45 * surfaceAlpha)
                badgeFill = latest ? Porcelain.cocoa : Porcelain.champagne
                badgeInk = latest ? Porcelain.glaze : Porcelain.ink
            } else {
                // AppKit draws the entire bezel or glass surface, including its highlights.
                face.borderWidth = 0
                face.shadowOpacity = 0
                ink = .labelColor
                let dark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                halo = dark ? .black : .white
                plateColors = [.controlColor, .windowBackgroundColor]
                plateEdge = .separatorColor
                badgeFill = .windowBackgroundColor
                badgeInk = .labelColor
            }

            for (index, plate) in backingPlates.enumerated() {
                plate.fillColor = plateColors[index].withAlphaComponent(surfaceAlpha).cgColor
                plate.strokeColor = plateEdge.cgColor
                plate.lineWidth = 1
            }
            badgePill.backgroundColor = badgeFill.cgColor
            badgePill.borderColor = plateEdge.cgColor
            badgePill.borderWidth = 1
            badge.foregroundColor = badgeInk.cgColor
            title.foregroundColor = ink.cgColor
            title.shadowColor = halo.cgColor
            title.shadowOpacity = Float(min(0.9, max(0, 2 * (0.65 - surfaceAlpha))))
        }
    }

    private func makeGlass() -> NSView {
        if #available(macOS 26.0, *) {
            let glass = NSGlassEffectView()
            glass.style = .regular
            glass.cornerRadius = 13
            return glass
        }
        let blur = NSVisualEffectView()
        blur.material = .popover
        blur.blendingMode = .behindWindow
        blur.state = .active
        blur.wantsLayer = true
        blur.layer?.cornerRadius = 13
        blur.layer?.masksToBounds = true
        return blur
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
        animation.timingFunction = CAMediaTimingFunction(name: .linear)
        animation.fillMode = .forwards
        animation.isRemovedOnCompletion = false
        layer.add(animation, forKey: "lifetime")
    }

    func move(to baseX: CGFloat, initialX: CGFloat, now: CFTimeInterval, lifetime: TimeInterval, reduceMotion: Bool) {
        let age = max(0, now - born)
        let remaining = lifetime - age
        guard remaining > 0 else { return }
        if reduceMotion {
            layer.removeAnimation(forKey: "slide")
            host.setFrameOrigin(CGPoint(x: baseX, y: 3))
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
        let destination = x(at: lifetime)
        host.setFrameOrigin(CGPoint(x: destination, y: 3))
        let slide = CAKeyframeAnimation(keyPath: "transform.translation.x")
        slide.duration = remaining
        slide.timingFunction = CAMediaTimingFunction(name: .linear)
        slide.keyTimes = times.map { NSNumber(value: ($0 - age) / remaining) }
        slide.values = ([initialX] + times.dropFirst().map(x(at:))).map { $0 - destination }
        slide.timingFunctions = (1..<times.count).map { CAMediaTimingFunction(name: $0 == 1 ? .easeOut : .linear) }
        layer.add(slide, forKey: "slide")
    }
}
