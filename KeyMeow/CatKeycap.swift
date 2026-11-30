import AppKit
import CoreText

/// The master artwork is 100 × 76 units. Its ears and cheeks stay at their original size.
final class CatKeycap: NSView {
    static let height: CGFloat = 61
    static let goldenPalette = Palette(.golden)!
    private static let unit = height / 76
    private static let font = NSFont.systemFont(ofSize: 30, weight: .medium)
    private static let numberFont = NSFont(name: "HelveticaNeue-Bold", size: 17.8)
        ?? .monospacedDigitSystemFont(ofSize: 17.8, weight: .bold)
    private static let returnMask = artwork(named: "return")
    private static var fronts: [RibbonTheme: Front] = [:]

    override var isFlipped: Bool { true }
    private let text: CTLine
    private let isReturn: Bool
    private let symbolLegend: KeycapSymbolLegend?
    private let nominalWidth: CGFloat
    private var theme: RibbonTheme = .golden
    private var palette = CatKeycap.goldenPalette
    private var surfaceOpacity: CGFloat = 1
    private var count = 1
    private var number: CTLine?
    private var extraEarWidth: CGFloat = 0

    init(label: String, symbolLegend: KeycapSymbolLegend? = nil) {
        self.symbolLegend = symbolLegend
        text = Self.line(label, font: Self.font)
        isReturn = label == "↩"
        let width: CGFloat
        if let symbolLegend {
            width = symbolLegend.image.size.width / Self.unit
        } else {
            width = isReturn ? 30.71 : CGFloat(CTLineGetTypographicBounds(text, nil, nil, nil))
        }
        nominalWidth = max(100, ceil((width + 62) / 8) * 8)
        super.init(frame: .zero)
        wantsLayer = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
        setAccessibilityElement(false)
    }

    required init?(coder: NSCoder) { nil }

    private var echoInset: CGFloat { count == 1 ? 0 : count == 2 ? 8 : 18 }
    var minimumWidth: CGFloat { ceil((100 + extraEarWidth + echoInset) * Self.unit) }
    var idealWidth: CGFloat { ceil((nominalWidth + extraEarWidth + echoInset) * Self.unit) }

    func use(_ theme: RibbonTheme, opacity: CGFloat) {
        if self.theme != theme, let colors = Palette(theme) {
            self.theme = theme
            palette = colors
        }
        surfaceOpacity = opacity
        needsDisplay = true
    }

    func setCount(_ count: Int) {
        self.count = count
        number = count > 1 ? Self.line(String(count), font: Self.numberFont, kern: -0.45) : nil
        // Two digits fit the original ear. Widen its pigment for longer counts without shrinking type.
        extraEarWidth = number.map { max(0, ceil(CTLineGetTypographicBounds($0, nil, nil, nil) - 20)) } ?? 0
        needsDisplay = true
    }

    override func setFrameSize(_ newSize: NSSize) {
        if newSize != frame.size { needsDisplay = true }
        super.setFrameSize(newSize)
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        if Self.fronts[theme] == nil, let image = Self.artwork(named: theme.rawValue) {
            Self.fronts[theme] = Front(image)
        }
        let unit = min(Self.unit, bounds.width / (100 + extraEarWidth + echoInset))
        guard unit > 0 else { return }
        let width = bounds.width / unit - echoInset
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.translateBy(x: echoInset * unit, y: (bounds.height - 76 * unit) / 2)
        ctx.scaleBy(x: unit, y: unit)
        ctx.setAlpha(surfaceOpacity)
        ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        if count > 2 { drawEcho(in: ctx, angle: -24, fill: palette.far) }
        if count > 1 { drawEcho(in: ctx, angle: -12, fill: palette.near) }
        Self.fronts[theme]?.draw(in: ctx, width: width, earExtension: extraEarWidth)
        if count == 1 {
            ctx.setFillColor(palette.inner)
            ctx.move(to: CGPoint(x: width - 13.3, y: 9.2))
            ctx.addLine(to: CGPoint(x: width - 13.3, y: 21.5))
            ctx.addLine(to: CGPoint(x: width - 24, y: 17.3))
            ctx.closePath()
            ctx.fillPath()
        }
        ctx.endTransparencyLayer()
        ctx.setAlpha(1)
        let legendX = (width - extraEarWidth) / 2 - 0.5
        if surfaceOpacity < 0.6 {
            ctx.setShadow(offset: .zero, blur: 1.8, color: palette.page.copy(alpha: 1 - surfaceOpacity))
        }
        let available = width - extraEarWidth - 26
        if let symbolLegend {
            let size = symbolLegend.image.size
            let scale = min(1 / Self.unit, available / size.width)
            draw(mask: symbolLegend.mask, in: ctx, centerX: legendX,
                 size: CGSize(width: size.width * scale, height: size.height * scale))
        } else if isReturn, let mask = Self.returnMask {
            draw(mask: mask, in: ctx, centerX: legendX, size: CGSize(width: 31.68, height: 27.36))
        } else {
            let visible = CTLineCreateTruncatedLine(text, Double(available), .end, Self.ellipsis) ?? text
            draw(visible, in: ctx, centerX: legendX, centerY: 45.8, ink: palette.ink)
        }
        if let number {
            ctx.setShadow(offset: .zero, blur: 0, color: nil)
            draw(number, in: ctx, centerX: width - 21 - extraEarWidth / 2,
                 centerY: 22, ink: palette.number)
        }
    }

    private func draw(mask: CGImage, in ctx: CGContext, centerX: CGFloat, size: CGSize) {
        ctx.saveGState()
        ctx.translateBy(x: centerX - size.width / 2, y: 45.8 + size.height / 2)
        ctx.scaleBy(x: 1, y: -1)
        let rect = CGRect(origin: .zero, size: size)
        ctx.clip(to: rect, mask: mask)
        ctx.setFillColor(palette.ink)
        ctx.fill(rect)
        ctx.restoreGState()
    }

    private static func line(_ string: String, font: NSFont, kern: CGFloat = 0) -> CTLine {
        CTLineCreateWithAttributedString(NSAttributedString(string: string, attributes: [
            .font: font, .kern: kern, NSAttributedString.Key(kCTForegroundColorFromContextAttributeName as String): true
        ]))
    }

    private static let ellipsis = line("…", font: font)

    private func draw(_ line: CTLine, in ctx: CGContext, centerX: CGFloat, centerY: CGFloat, ink: CGColor) {
        let inkBounds = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
        ctx.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
        ctx.textPosition = CGPoint(x: centerX - inkBounds.midX, y: centerY + inkBounds.midY)
        ctx.setFillColor(ink)
        CTLineDraw(line, ctx)
    }

    private func drawEcho(in ctx: CGContext, angle: CGFloat, fill: CGColor) {
        ctx.saveGState()
        ctx.translateBy(x: 18, y: 70)
        ctx.rotate(by: angle * .pi / 180)
        ctx.translateBy(x: -18, y: -70)
        ctx.addPath(Self.echo)
        ctx.setFillColor(fill)
        ctx.setStrokeColor(palette.page)
        ctx.setLineWidth(1.25)
        ctx.setLineJoin(.round)
        ctx.drawPath(using: .fillStroke)
        ctx.restoreGState()
    }

    private static let echo: CGPath = {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 9, y: 3))
        p.addQuadCurve(to: CGPoint(x: 10.5, y: 2.5), control: CGPoint(x: 9, y: 1.4))
        p.addLine(to: CGPoint(x: 33, y: 19.3))
        p.addLine(to: CGPoint(x: 26.2, y: 37.4))
        p.addLine(to: CGPoint(x: 26, y: 59))
        p.addLine(to: CGPoint(x: 20.4, y: 72.8))
        p.addQuadCurve(to: CGPoint(x: 5, y: 60.4), control: CGPoint(x: 13.6, y: 70.2))
        p.addLine(to: CGPoint(x: 1.8, y: 54))
        p.addLine(to: CGPoint(x: 2.3, y: 43))
        p.addLine(to: CGPoint(x: 8.3, y: 27.8))
        p.closeSubpath()
        return p
    }()

    private static func artwork(named name: String) -> CGImage? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "svg", subdirectory: "CatArt"),
              let vector = NSImage(contentsOf: url) else { return nil }
        let resolution = 4
        guard let context = CGContext(data: nil, width: Int(vector.size.width) * resolution,
            height: Int(vector.size.height) * resolution, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        context.scaleBy(x: CGFloat(resolution), y: CGFloat(resolution))
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        vector.draw(in: CGRect(origin: .zero, size: vector.size), from: .zero, operation: .copy, fraction: 1)
        NSGraphicsContext.restoreGraphicsState()
        return context.makeImage()
    }

    private struct Front {
        let slices: [CGImage]
        static let cuts = [0, 49, 51, 79, 80, 100]

        init?(_ image: CGImage) {
            let px = CGFloat(image.width) / 100
            slices = zip(Self.cuts, Self.cuts.dropFirst()).compactMap { lo, hi in
                image.cropping(to: CGRect(x: CGFloat(lo) * px, y: 0, width: CGFloat(hi - lo) * px,
                                          height: CGFloat(image.height)))
            }
            if slices.count != Self.cuts.count - 1 { return nil }
        }

        func draw(in ctx: CGContext, width: CGFloat, earExtension: CGFloat) {
            ctx.saveGState()
            ctx.translateBy(x: 0, y: 76)
            ctx.scaleBy(x: 1, y: -1)
            // Snap shared bitmap edges together. The horizontal center and the digit strip stretch independently.
            ctx.setShouldAntialias(false)
            ctx.interpolationQuality = .high
            let cuts: [CGFloat] = [0, 49, width - earExtension - 49, width - earExtension - 21, width - 20, width]
            for (index, slice) in slices.enumerated() {
                ctx.draw(slice, in: CGRect(x: cuts[index], y: 0, width: cuts[index + 1] - cuts[index], height: 76))
            }
            ctx.restoreGState()
        }
    }

    struct Palette {
        let ink, number, inner, far, near, page: CGColor

        init?(_ theme: RibbonTheme) {
            let values: (Int, Int, Int, Int, Int, Int)
            switch theme {
            case .golden: values = (0x51402C, 0x493923, 0xF3DAAB, 0xE3D4B5, 0xCDB585, 0xF8F5EC)
            case .siamese: values = (0x463932, 0xFFFAF3, 0xD2B9A4, 0xD8CBBF, 0xB6A395, 0xF6F4F0)
            case .blue: values = (0x354752, 0x263743, 0xDFE8E9, 0xD7E0E3, 0xADBFCA, 0xF2F4F4)
            case .ragdoll: values = (0x3D4651, 0x26313B, 0xE1D9DB, 0xD9DFE1, 0xABB8C4, 0xF4F4F1)
            case .maine: values = (0x51382C, 0x322017, 0xEFD0AA, 0xE3D2BE, 0xC2AA90, 0xF8F3ED)
            case .calico: values = (0x463B33, 0xFCF7ED, 0xE4CDBA, 0xE5D6C6, 0xC4AD99, 0xF7F5F0)
            case .leopardCat: values = (0x3E332B, 0xFFF7E5, 0xF2DAB2, 0xE5D5B9, 0xC7AE87, 0xF8F4EA)
            case .americanShorthair: values = (0x363A40, 0xF6F5F0, 0xD8C7BF, 0xDCDCDC, 0xB5B7B8, 0xF4F4F2)
            case .bicolor: values = (0x30353B, 0xFAF9F5, 0xC2B7B5, 0xD4D3D1, 0x9B9B9D, 0xF6F5F2)
            case .siberian: values = (0x4D4136, 0x3A3027, 0xEBD1B4, 0xDED5C7, 0xBDB09D, 0xF7F5EF)
            case .appleLight, .glass, .appleBlack: return nil
            }
            func color(_ rgb: Int) -> CGColor {
                NSColor(srgbRed: CGFloat((rgb >> 16) & 255) / 255, green: CGFloat((rgb >> 8) & 255) / 255,
                        blue: CGFloat(rgb & 255) / 255, alpha: 1).cgColor
            }
            (ink, number, inner, far, near, page) = (color(values.0), color(values.1), color(values.2),
                                                       color(values.3), color(values.4), color(values.5))
        }
    }
}
