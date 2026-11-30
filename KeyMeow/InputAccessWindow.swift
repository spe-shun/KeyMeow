import AppKit

private final class ApplicationDragStrip: NSView, NSDraggingSource {
    private let applicationURL = Bundle.main.bundleURL
    private let icon = CatKeycap(label: "↩")
    private let hint = NSTextField(labelWithString: String(localized: "+ drag into list"))
    private var mouseDownPoint: NSPoint?

    override var isFlipped: Bool { true }

    init() {
        super.init(frame: .zero)
        icon.use(.golden, opacity: 1)
        let name = NSTextField(labelWithString: "KeyMeow")
        name.font = .systemFont(ofSize: 16, weight: .semibold)
        name.textColor = NSColor(cgColor: CatKeycap.goldenPalette.ink)
        hint.font = .systemFont(ofSize: 13, weight: .medium)
        hint.textColor = name.textColor?.withAlphaComponent(0.88)

        for view in [icon, name, hint] {
            view.setAccessibilityElement(false)
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        setAccessibilityElement(true)
        setAccessibilityRole(.image)
        setAccessibilityLabel(name.stringValue)
        setAccessibilityHelp(hint.stringValue)
        NSLayoutConstraint.activate([
            icon.leadingAnchor.constraint(equalTo: leadingAnchor),
            icon.centerYAnchor.constraint(equalTo: centerYAnchor),
            icon.widthAnchor.constraint(equalToConstant: 65),
            icon.heightAnchor.constraint(equalToConstant: 50),
            name.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 10),
            name.centerYAnchor.constraint(equalTo: centerYAnchor, constant: 1),
            hint.leadingAnchor.constraint(greaterThanOrEqualTo: name.trailingAnchor, constant: 20),
            hint.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            hint.firstBaselineAnchor.constraint(equalTo: name.firstBaselineAnchor)
        ])
    }

    required init?(coder: NSCoder) { nil }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let palette = CatKeycap.goldenPalette
        // Start the ivory face behind the cat, leaving the ears and cheek tufts free.
        let left = icon.frame.midX, right = bounds.maxX - 0.5
        let top = bounds.midY - 16, bottom = bounds.midY + 18
        let cut: CGFloat = 6
        ctx.move(to: CGPoint(x: left, y: top))
        ctx.addLine(to: CGPoint(x: right - cut, y: top))
        ctx.addLine(to: CGPoint(x: right, y: top + cut))
        ctx.addLine(to: CGPoint(x: right, y: bottom - cut))
        ctx.addLine(to: CGPoint(x: right - cut, y: bottom))
        ctx.addLine(to: CGPoint(x: left, y: bottom))
        ctx.closePath()
        ctx.setFillColor(palette.page)
        ctx.setStrokeColor(palette.near)
        ctx.setLineWidth(1)
        ctx.setLineJoin(.round)
        ctx.drawPath(using: .fillStroke)

        let divider = NSRect(x: hint.frame.minX - 11, y: bounds.midY - 5, width: 1, height: 13)
        ctx.setFillColor(palette.far)
        ctx.fill(divider)
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        super.hitTest(point) == nil ? nil : self
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .openHand)
    }

    override func mouseDown(with event: NSEvent) {
        mouseDownPoint = convert(event.locationInWindow, from: nil)
    }

    override func mouseUp(with event: NSEvent) { mouseDownPoint = nil }

    override func mouseDragged(with event: NSEvent) {
        guard let start = mouseDownPoint else { return }
        let point = convert(event.locationInWindow, from: nil)
        guard hypot(point.x - start.x, point.y - start.y) >= 3 else { return }
        mouseDownPoint = nil

        let item = NSDraggingItem(pasteboardWriter: applicationURL as NSURL)
        let imageSize = icon.bounds.size
        let image: NSImage
        if let artwork = icon.bitmapImageRepForCachingDisplay(in: icon.bounds) {
            icon.cacheDisplay(in: icon.bounds, to: artwork)
            image = NSImage(size: imageSize)
            image.addRepresentation(artwork)
        } else {
            image = NSWorkspace.shared.icon(forFile: applicationURL.path)
        }
        let origin = NSPoint(x: point.x - imageSize.width / 2, y: point.y - imageSize.height / 2)
        item.setDraggingFrame(NSRect(origin: origin, size: imageSize), contents: image)
        beginDraggingSession(with: [item], event: event, source: self)
    }

    func draggingSession(_ session: NSDraggingSession,
                         sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        context == .outsideApplication ? .copy : []
    }
}

final class InputAccessWindow {
    static let preferredSize = NSSize(width: 304, height: 54)

    private let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                                backing: .buffered, defer: false)
    var isVisible: Bool { panel.isVisible }

    init() {
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.isMovable = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .floating
        panel.animationBehavior = .none
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        panel.contentView = ApplicationDragStrip()
    }

    func show(at frame: NSRect) {
        if panel.frame != frame { panel.setFrame(frame, display: true) }
        if !panel.isVisible { panel.orderFrontRegardless() }
    }

    func close() { panel.close() }
}
