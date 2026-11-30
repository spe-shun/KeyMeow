import AppKit

/// A template shared by the AppKit key surfaces and the cat artwork's CGContext.
struct KeycapSymbolLegend {
    let image: NSImage
    let mask: CGImage
    let accessibilityLabel: String

    init?(label: String) {
        let tokens = label.split(separator: " ").map(String.init)
        let glyphs = tokens.map { KeyGlyph.forLabelToken($0) }
        guard glyphs.contains(where: { $0 != nil }) else { return nil }

        let font = NSFont.systemFont(ofSize: 25, weight: .medium)
        let configuration = NSImage.SymbolConfiguration(pointSize: font.pointSize, weight: .medium)
        let components: [NSImage] = zip(tokens, glyphs).map { token, glyph in
            if let glyph, let symbol = NSImage(systemSymbolName: glyph.symbolName, accessibilityDescription: nil)?
                .withSymbolConfiguration(configuration) {
                return symbol
            }
            let text = NSAttributedString(string: glyph?.fallback ?? token, attributes: [
                .font: font, .foregroundColor: NSColor.black
            ])
            return NSImage(size: text.size(), flipped: false) { _ in
                text.draw(at: .zero)
                return true
            }
        }
        let gap: CGFloat = 4
        let size = NSSize(width: ceil(components.reduce(0) { $0 + $1.size.width } + CGFloat(components.count - 1) * gap),
                          height: ceil(components.map { $0.size.height }.max() ?? 0))
        // Keep the alpha at 3x so thin symbols stay crisp on Retina screens in both renderers.
        let scale: CGFloat = 3
        guard let context = CGContext(data: nil, width: Int(size.width * scale), height: Int(size.height * scale),
            bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.scaleBy(x: scale, y: scale)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        var x: CGFloat = 0
        for part in components {
            let origin = NSPoint(x: x, y: (size.height - part.size.height) / 2)
            part.draw(at: origin, from: .zero, operation: .sourceOver, fraction: 1)
            x += part.size.width + gap
        }
        NSGraphicsContext.restoreGraphicsState()
        guard let mask = context.makeImage() else { return nil }
        self.mask = mask
        image = NSImage(cgImage: mask, size: size)
        image.isTemplate = true
        accessibilityLabel = zip(tokens, glyphs).map { $1?.accessibilityLabel ?? $0 }.joined(separator: " ")
    }
}
