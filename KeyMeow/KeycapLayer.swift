import AppKit
import QuartzCore

// Shared with the app icon: warm porcelain, champagne and charcoal.
private enum Porcelain {
    static let glaze = color(0xfffaf1)
    static let ivory = color(0xeee6da)
    static let champagne = color(0xecd6af)
    static let sand = color(0xc6b9a8)
    static let smoke = color(0x625950)
    static let graphite = color(0x423c37)
    static let ink = color(0x292420)

    static func color(_ rgb: UInt32) -> NSColor {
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
    static let height: CGFloat = 55
    private static let titleFont = NSFont.systemFont(ofSize: 27, weight: .medium)
    private static let countFont = NSFont.monospacedDigitSystemFont(ofSize: 14, weight: .semibold)

    private let host = KeycapView()
    var view: NSView { host }
    var layer: CALayer { host.layer! }
    private let foreground = NSView()
    private var material: NSView?
    private let silver = CAGradientLayer()
    private let inset = CALayer()
    private let glassEdge = CAGradientLayer()
    private let edgeMask = CAShapeLayer()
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
    private var lastStyle: (depth: Int, opacity: CGFloat, theme: RibbonTheme, dark: Bool)?

    init(label: String, now: CFTimeInterval, theme: RibbonTheme) {
        self.label = label
        born = now
        lastPress = now
        titleWidth = ceil((label as NSString).size(withAttributes: [.font: Self.titleFont]).width)
        host.wantsLayer = true
        foreground.layer = face
        foreground.wantsLayer = true
        foreground.autoresizingMask = [.width, .height]
        host.addSubview(foreground)
        face.shadowColor = Porcelain.ink.cgColor
        face.shadowOffset = CGSize(width: 0, height: -3)
        silver.startPoint = CGPoint(x: 0.5, y: 1)
        silver.endPoint = CGPoint(x: 0.5, y: 0)
        silver.cornerRadius = 6
        face.addSublayer(silver)
        inset.cornerRadius = 5
        inset.borderWidth = 1
        face.addSublayer(inset)
        glassEdge.startPoint = CGPoint(x: 0.2, y: 1)
        glassEdge.endPoint = CGPoint(x: 0.8, y: 0)
        glassEdge.locations = [0, 0.48, 1]
        edgeMask.fillColor = nil
        edgeMask.strokeColor = NSColor.white.cgColor
        edgeMask.lineWidth = 1
        glassEdge.mask = edgeMask
        face.addSublayer(glassEdge)

        for (textLayer, font) in [(title, Self.titleFont), (badge, Self.countFont)] {
            textLayer.font = font
            textLayer.fontSize = font.pointSize
            textLayer.alignmentMode = .center
            textLayer.truncationMode = .end
            textLayer.shadowOffset = .zero
            textLayer.shadowRadius = 1
            face.addSublayer(textLayer)
        }
        title.string = label
        badge.isHidden = true
        face.addSublayer(groove)
        style(depth: 0, opacity: 0.70, theme: theme)
        host.appearanceChanged = { [weak self] in
            if let self, let style = self.lastStyle {
                self.style(depth: style.depth, opacity: style.opacity, theme: style.theme)
            }
        }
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
        host.setFrameSize(bounds.size)
        foreground.frame = bounds
        material?.frame = bounds
        glassEdge.frame = bounds
        edgeMask.contentsScale = scale
        edgeMask.frame = bounds
        edgeMask.path = CGPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5),
                               cornerWidth: 12.5, cornerHeight: 12.5, transform: nil)
        silver.frame = bounds.insetBy(dx: 1, dy: 1)
        inset.frame = bounds.insetBy(dx: 2, dy: 2).offsetBy(dx: 0, dy: 0.5)
        face.shadowPath = CGPath(roundedRect: bounds, cornerWidth: face.cornerRadius, cornerHeight: face.cornerRadius, transform: nil)
        title.contentsScale = scale
        badge.contentsScale = scale
        let titleHeight = ceil(Self.titleFont.ascender - Self.titleFont.descender + Self.titleFont.leading)
        title.frame = CGRect(x: 8, y: round((Self.height - titleHeight) / 2), width: max(0, width - badgeWidth - 16), height: titleHeight)
        let badgeHeight = ceil(Self.countFont.ascender - Self.countFont.descender + Self.countFont.leading)
        badge.frame = CGRect(x: width - badgeWidth - 5, y: round((Self.height - badgeHeight) / 2),
                             width: badgeWidth, height: badgeHeight)
        groove.frame = CGRect(x: 12, y: 3, width: max(0, width - 24), height: 1)
    }

    func style(depth: Int, opacity: CGFloat, theme: RibbonTheme) {
        let dark = host.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        if let lastStyle, lastStyle == (depth, opacity, theme, dark) { return }
        let sameTheme = lastStyle?.theme == theme
        lastStyle = (depth, opacity, theme, dark)
        if !sameTheme {
            material?.removeFromSuperview()
            material = nil
            if theme == .glass {
                let effect = makeGlass()
                effect.frame = host.bounds
                effect.autoresizingMask = [.width, .height]
                host.addSubview(effect, positioned: .below, relativeTo: foreground)
                material = effect
            }
        }

        let latest = depth == 0
        // De-emphasize older surfaces, keeping symbols and repeat counts at full contrast.
        let surfaceAlpha = opacity * (1 - min(0.24, CGFloat(depth) * 0.065))
        CATransaction.begin()
        CATransaction.setDisableActions(!sameTheme)
        CATransaction.setAnimationDuration(0.16)
        defer { CATransaction.commit() }
        face.cornerRadius = theme == .classic ? 7 : 13
        face.cornerCurve = .continuous
        silver.isHidden = theme != .classic
        inset.isHidden = theme != .classic
        groove.isHidden = theme == .glass
        glassEdge.isHidden = theme != .glass

        let lightInk: Bool
        switch theme {
        case .original:
            lightInk = !latest
            let fill = latest ? Porcelain.glaze : Porcelain.ink
            face.backgroundColor = fill.withAlphaComponent(surfaceAlpha).cgColor
            face.borderWidth = 1
            face.borderColor = Porcelain.ivory.withAlphaComponent(latest ? 0.75 : 0.43).cgColor
            face.shadowOpacity = 0.25
            face.shadowRadius = 5
            groove.backgroundColor = (latest ? Porcelain.smoke : Porcelain.champagne)
                .withAlphaComponent(0.35 * surfaceAlpha).cgColor

        case .glass:
            lightInk = dark
            material?.alphaValue = surfaceAlpha
            // The same translucent glaze warms the system glass and the earlier popover material.
            let tint = dark ? Porcelain.graphite : Porcelain.champagne
            face.backgroundColor = tint.withAlphaComponent(surfaceAlpha * (dark ? 0.30 : 0.23)).cgColor
            glassEdge.colors = [
                Porcelain.glaze.withAlphaComponent(0.88 * surfaceAlpha).cgColor,
                Porcelain.ivory.withAlphaComponent(0.10 * surfaceAlpha).cgColor,
                Porcelain.champagne.withAlphaComponent(0.50 * surfaceAlpha).cgColor
            ]
            face.borderWidth = 0
            face.shadowOpacity = 0

        case .classic:
            lightInk = dark
            let top: NSColor
            let bottom: NSColor
            if dark {
                top = latest ? Porcelain.smoke : Porcelain.color(0x534c45)
                bottom = latest ? Porcelain.graphite : Porcelain.color(0x332e2a)
            } else {
                top = latest ? Porcelain.glaze : Porcelain.ivory
                bottom = latest ? Porcelain.color(0xded6ca) : Porcelain.sand
            }
            face.backgroundColor = nil
            face.borderWidth = 1
            face.borderColor = (dark ? Porcelain.ink : Porcelain.smoke).withAlphaComponent(surfaceAlpha).cgColor
            face.shadowOpacity = 0.20
            face.shadowRadius = 2
            silver.colors = [top, bottom].map { $0.withAlphaComponent(surfaceAlpha).cgColor }
            inset.borderColor = Porcelain.glaze.withAlphaComponent((dark ? 0.32 : 0.92) * surfaceAlpha).cgColor
            groove.backgroundColor = Porcelain.ink.withAlphaComponent(0.30 * surfaceAlpha).cgColor
        }

        let ink = lightInk ? Porcelain.glaze : Porcelain.ink
        let halo = lightInk ? Porcelain.ink : Porcelain.glaze
        for text in [title, badge] {
            text.foregroundColor = ink.cgColor
            text.shadowColor = halo.cgColor
            // A tight opposing edge keeps thin glyphs legible over a low-opacity keycap.
            text.shadowOpacity = Float(min(0.9, max(0, 2 * (0.65 - surfaceAlpha))))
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
            host.setFrameOrigin(CGPoint(x: baseX, y: 9))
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
        host.setFrameOrigin(CGPoint(x: destination, y: 9))
        let slide = CAKeyframeAnimation(keyPath: "transform.translation.x")
        slide.duration = remaining
        slide.timingFunction = CAMediaTimingFunction(name: .linear)
        slide.keyTimes = times.map { NSNumber(value: ($0 - age) / remaining) }
        slide.values = ([initialX] + times.dropFirst().map(x(at:))).map { $0 - destination }
        slide.timingFunctions = (1..<times.count).map { CAMediaTimingFunction(name: $0 == 1 ? .easeOut : .linear) }
        layer.add(slide, forKey: "slide")
    }
}
