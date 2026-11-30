import AppKit
import QuartzCore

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
    private static let titleFont = NSFont.systemFont(ofSize: 26, weight: .medium)
    private static let appleLightFont = NSFont.systemFont(ofSize: 27, weight: .medium)
    private static let countFont = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .semibold)

    private let host = KeycapView()
    var view: NSView { host }
    var layer: CALayer { host.layer! }
    private let foreground = NSView()
    private var surface: StandardKeySurface?
    private let glyphView: NSImageView?
    private let glyphOutline: NSImageView?

    private static let returnSymbol = NSImage(systemSymbolName: "return", accessibilityDescription: nil)?
        .withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: 25, weight: .medium))
    // Expand just the glyphs' alpha so the halo follows their silhouette on a busy desktop.
    private static func outline(of symbol: NSImage) -> NSImage {
        let size = NSSize(width: symbol.size.width + 4, height: symbol.size.height + 4)
        let image = NSImage(size: size, flipped: false) { _ in
            for index in 0..<8 {
                let angle = CGFloat(index) * .pi / 4
                let point = NSPoint(x: 2 + cos(angle), y: 2 + sin(angle))
                symbol.draw(at: point, from: .zero, operation: .sourceOver, fraction: 1)
            }
            return true
        }
        image.isTemplate = true
        return image
    }
    private static let returnOutlineSymbol = returnSymbol.map(outline)
    private let backingPlates = [CAShapeLayer(), CAShapeLayer()]
    private let cat: CatKeycap
    let label: String
    let born: CFTimeInterval
    var lastPress: CFTimeInterval
    private(set) var count = 1
    private let face = CALayer()
    private let title = CATextLayer()
    private let titleOutline = CATextLayer()
    private let badgePill = CALayer()
    private let badge = CATextLayer()
    private var titleWidth: CGFloat = 0
    private var badgeWidth: CGFloat = 0
    private var lastStyle: (depth: Int, opacity: CGFloat, theme: RibbonTheme, appearance: NSAppearance.Name)?

    init(label: String, now: CFTimeInterval, theme: RibbonTheme) {
        self.label = label
        let symbolLegend = KeycapSymbolLegend(label: label)
        func makeView(_ image: NSImage) -> NSImageView {
            let glyph = NSImageView(image: image)
            glyph.imageScaling = .scaleProportionallyDown
            glyph.setAccessibilityElement(false)
            return glyph
        }
        let image = symbolLegend?.image ?? (label == "↩" ? Self.returnSymbol : nil)
        glyphView = image.map(makeView)
        let outline = symbolLegend.map { Self.outline(of: $0.image) } ?? (label == "↩" ? Self.returnOutlineSymbol : nil)
        glyphOutline = outline.map(makeView)
        cat = CatKeycap(label: label, symbolLegend: symbolLegend)
        born = now
        lastPress = now
        host.wantsLayer = true
        if let symbolLegend {
            host.setAccessibilityElement(true)
            host.setAccessibilityRole(.image)
            host.setAccessibilityLabel(symbolLegend.accessibilityLabel)
        }
        for (index, plate) in backingPlates.enumerated() {
            plate.zPosition = -CGFloat(index + 1)
            plate.isHidden = true
            layer.addSublayer(plate)
        }
        foreground.layer = face
        foreground.wantsLayer = true
        host.addSubview(foreground)
        host.addSubview(cat)
        badgePill.zPosition = 1
        badgePill.cornerRadius = Self.badgeHeight / 2
        badgePill.isHidden = true
        layer.addSublayer(badgePill)
        badgePill.addSublayer(badge)
        face.addSublayer(titleOutline)
        face.addSublayer(title)
        if let glyphOutline { foreground.addSubview(glyphOutline) }
        if let glyphView { foreground.addSubview(glyphView) }
        for (textLayer, font) in [(title, Self.titleFont), (titleOutline, Self.titleFont), (badge, Self.countFont)] {
            textLayer.font = font
            textLayer.fontSize = font.pointSize
            textLayer.alignmentMode = .center
            textLayer.truncationMode = .end
        }
        title.string = label
        style(depth: 0, opacity: KeycapOpacity.fraction(KeycapOpacity.initial), theme: theme)
        host.appearanceChanged = { [weak self] in
            if let self, let style = self.lastStyle {
                self.style(depth: style.depth, opacity: style.opacity, theme: style.theme)
            }
        }
    }

    private var stackWidth: CGFloat { CGFloat(min(count - 1, backingPlates.count)) * Self.plateOffset }
    private var isCat: Bool { lastStyle?.theme.isCat == true }
    private var legendFont: NSFont { lastStyle?.theme == .appleLight ? Self.appleLightFont : Self.titleFont }
    var minimumWidth: CGFloat { isCat ? cat.minimumWidth : stackWidth + max(60, badgeWidth + 8) }
    var idealWidth: CGFloat { isCat ? cat.idealWidth : max(minimumWidth, stackWidth + titleWidth + 32) }

    func increment(at now: CFTimeInterval) {
        count += 1
        lastPress = now
        let string = String(count)
        badge.string = string
        cat.setCount(count)
        badgePill.isHidden = isCat
        let textWidth = ceil((string as NSString).size(withAttributes: [.font: Self.countFont]).width)
        badgeWidth = max(Self.badgeHeight, textWidth + 8)
        layoutBadge()
    }

    func size(width: CGFloat, scale: CGFloat) {
        host.setFrameSize(CGSize(width: width, height: Self.height))
        if isCat {
            cat.frame = CGRect(x: 0, y: (Self.height - CatKeycap.height) / 2, width: width, height: CatKeycap.height)
            cat.layer?.contentsScale = scale
            return
        }
        foreground.frame = CGRect(x: stackWidth, y: 2 * Self.plateOffset,
                                  width: max(0, width - stackWidth), height: Self.faceHeight)
        surface?.frame = foreground.frame
        let bounds = foreground.bounds
        let radius = surface?.radius ?? 9
        let outline = CGPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5),
                             cornerWidth: radius, cornerHeight: radius, transform: nil)
        if count > 1 {
            var shift = CGAffineTransform(translationX: Self.plateOffset, y: Self.plateOffset)
            // Only paint the part that protrudes from behind the next translucent keycap.
            let exposed = outline.subtracting(outline.copy(using: &shift)!)
            for (index, plate) in backingPlates.enumerated() where index < count - 1 {
                let offset = -CGFloat(index + 1) * Self.plateOffset
                plate.frame = foreground.frame.offsetBy(dx: offset, dy: offset)
                plate.contentsScale = scale
                plate.path = exposed
                plate.isHidden = false
            }
        }
        title.contentsScale = scale
        titleOutline.contentsScale = scale
        badge.contentsScale = scale
        let font = legendFont
        let titleHeight = ceil(font.ascender - font.descender + font.leading)
        let titleOffset: CGFloat = lastStyle?.theme == .appleLight ? 0 : 1
        title.frame = CGRect(x: 8, y: round((bounds.height - titleHeight) / 2) + titleOffset,
                             width: max(0, bounds.width - 16), height: titleHeight)
        titleOutline.frame = title.frame
        let glyphFrame = bounds.insetBy(dx: 8, dy: 3).offsetBy(dx: 0, dy: 1)
        glyphView?.frame = glyphFrame
        glyphOutline?.frame = glyphFrame.insetBy(dx: -2, dy: -2)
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
            if label != "↩", let image = glyphView?.image {
                titleWidth = image.size.width
            } else {
                titleWidth = ceil((label as NSString).size(withAttributes: [.font: legendFont]).width)
            }
            surface?.removeFromSuperview()
            surface = theme.isCat ? nil : StandardKeySurface(theme: theme)
            cat.isHidden = !theme.isCat
            foreground.isHidden = theme.isCat
            badgePill.isHidden = theme.isCat || count == 1
            for plate in backingPlates { plate.isHidden = true }
            if let surface {
                surface.frame = foreground.frame
                host.addSubview(surface, positioned: .below, relativeTo: foreground)
            }
        }

        let surfaceAlpha = opacity * (1 - min(0.24, CGFloat(depth) * 0.065))
        CATransaction.begin()
        CATransaction.setDisableActions(!sameTheme)
        CATransaction.setAnimationDuration(0.16)
        defer { CATransaction.commit() }
        if theme.isCat {
            cat.use(theme, opacity: surfaceAlpha)
            return
        }
        let useSymbol = glyphView != nil && (label != "↩" || theme != .appleLight)
        title.isHidden = useSymbol
        glyphView?.isHidden = !useSymbol
        surface?.alphaValue = surfaceAlpha
        let keyAppearance = theme == .appleBlack ? NSAppearance(named: .darkAqua) ?? appearance : appearance
        keyAppearance.performAsCurrentDrawingAppearance {
            let dark = keyAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let plateColors: [NSColor]
            switch theme {
            case .appleLight:
                let grays: [CGFloat] = dark ? [0.31, 0.37] : [0.86, 0.78]
                plateColors = grays.map { NSColor(srgbRed: $0, green: $0, blue: $0, alpha: 1) }
            case .appleBlack:
                plateColors = [NSColor(white: 0.21, alpha: 1), NSColor(white: 0.15, alpha: 1)]
            default:
                plateColors = [.controlColor, .windowBackgroundColor]
            }
            for (index, plate) in backingPlates.enumerated() {
                plate.fillColor = plateColors[index].withAlphaComponent(surfaceAlpha).cgColor
                plate.strokeColor = NSColor.separatorColor.withAlphaComponent(0.36 * surfaceAlpha).cgColor
                plate.lineWidth = theme == .appleLight ? 0 : 0.8
            }
            badgePill.backgroundColor = NSColor.controlBackgroundColor.cgColor
            badgePill.borderColor = NSColor.separatorColor.cgColor
            badgePill.borderWidth = 0.7
            badge.foregroundColor = NSColor.labelColor.cgColor
            let ink = theme == .appleBlack ? NSColor(white: 0.98, alpha: 1) : NSColor.labelColor
            let haloStrength = max(theme == .glass ? 0.50 : 0, min(1, (0.72 - surfaceAlpha) * 1.8))
            let halo = (dark ? NSColor.black : .white).withAlphaComponent(haloStrength)
            // Resolve the ink now in the key's appearance, and use the same attributed
            // layout for both layers so the backing outline follows every glyph exactly.
            let resolvedInk = NSColor(cgColor: ink.cgColor) ?? ink
            title.string = NSAttributedString(string: label, attributes: [
                .font: legendFont, .foregroundColor: resolvedInk
            ])
            titleOutline.isHidden = useSymbol || haloStrength == 0
            if !titleOutline.isHidden {
                titleOutline.string = NSAttributedString(string: label, attributes: [
                    .font: legendFont, .foregroundColor: halo, .strokeColor: halo, .strokeWidth: -7
                ])
            }
            glyphView?.contentTintColor = resolvedInk
            glyphOutline?.contentTintColor = halo
            glyphOutline?.isHidden = !useSymbol || haloStrength == 0
        }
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
