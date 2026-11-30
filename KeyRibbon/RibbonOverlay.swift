import AppKit
import QuartzCore

private final class RibbonPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Call on the main thread. Idle state has no visible window, timers or animations.
final class RibbonOverlay: NSObject {
    private var panel: RibbonPanel?
    private let canvas = CALayer()
    private var cards: [KeycapLayer] = []
    private var expiry: Timer?
    private var limit = 4
    private var lifetime: TimeInterval = 3
    private var opacity: CGFloat = 0.70

    override init() {
        super.init()
        NotificationCenter.default.addObserver(self, selector: #selector(displayChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    deinit {
        expiry?.invalidate()
        NotificationCenter.default.removeObserver(self)
    }

    func configure(limit: Int, lifetime: TimeInterval, opacity: CGFloat) {
        self.limit = max(1, min(8, limit))
        self.lifetime = max(0.5, min(10, lifetime))
        self.opacity = max(0.15, min(1, opacity))
        guard !cards.isEmpty else { return }
        let now = CACurrentMediaTime()
        prune(at: now)
        guard !cards.isEmpty else { clear(); return }
        update(at: now, refreshFade: true)
        scheduleExpiry()
    }

    func show(_ label: String, isRepeat: Bool) {
        guard !label.isEmpty, let screen = targetScreen else { return }
        let now = CACurrentMediaTime()
        prune(at: now)
        let panel = ensurePanel()
        let oldFrame = panel.frame
        place(panel, on: screen)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        if let last = cards.last, last.label == label, isRepeat || now - last.lastPress <= 0.26 {
            let oldWidth = last.idealWidth
            last.increment(at: now)
            if last.idealWidth != oldWidth || oldFrame != panel.frame { update(at: now) }
        } else {
            let card = KeycapLayer(label: label, now: now)
            cards.append(card)
            prune(at: now)
            canvas.addSublayer(card.layer)
            card.fade(age: 0, lifetime: lifetime)
            update(at: now, newCard: card)
        }
        if !panel.isVisible { panel.orderFrontRegardless() }
        scheduleExpiry()
    }

    func clear() {
        expiry?.invalidate()
        expiry = nil
        for card in cards { card.layer.removeFromSuperlayer() }
        cards.removeAll(keepingCapacity: true)
        panel?.orderOut(nil)
    }

    private var targetScreen: NSScreen? {
        let point = NSEvent.mouseLocation
        return NSScreen.screens.first { $0.frame.contains(point) } ?? NSScreen.main
    }

    private func ensurePanel() -> RibbonPanel {
        if let panel { return panel }
        let window = RibbonPanel(contentRect: .zero, styleMask: [.nonactivatingPanel, .borderless],
                                 backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        window.isOpaque = false
        window.hasShadow = false
        window.backgroundColor = .clear
        window.ignoresMouseEvents = true
        window.hidesOnDeactivate = false
        window.level = .statusBar
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        let view = NSView()
        view.layer = canvas
        view.wantsLayer = true
        window.contentView = view
        panel = window
        return window
    }

    private func place(_ panel: NSPanel, on screen: NSScreen) {
        let available = screen.visibleFrame
        let width = min(960, available.width)
        let frame = NSRect(x: available.maxX - width, y: available.minY + 25, width: width, height: 76)
        if panel.frame != frame { panel.setFrame(frame, display: false) }
    }

    @objc private func displayChanged() {
        guard !cards.isEmpty, let panel, let screen = targetScreen else { return }
        place(panel, on: screen)
        update(at: CACurrentMediaTime())
    }

    private func prune(at now: TimeInterval) {
        while let first = cards.first, cards.count > limit || now >= first.born + lifetime {
            cards.removeFirst().layer.removeFromSuperlayer()
        }
    }

    private func update(at now: TimeInterval, newCard: KeycapLayer? = nil, refreshFade: Bool = false) {
        guard let panel, !cards.isEmpty else { return }
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let windowWidth = panel.frame.width
        let gap: CGFloat = 10
        // Reserve room for the final left drift and constrain unusually long key names.
        let available = max(1, windowWidth - 68 - 8 * lifetime - gap * CGFloat(cards.count - 1))
        var widths = cards.map(\.idealWidth)
        var overflow = widths.reduce(0, +) - available
        // Cap the widest faces first so short keys keep their natural proportions.
        for index in widths.indices.sorted(by: { widths[$0] > widths[$1] }) where overflow > 0 {
            let shrink = min(overflow, max(0, widths[index] - 60))
            widths[index] -= shrink
            overflow -= shrink
        }

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        var right = windowWidth - 31
        for index in cards.indices.reversed() {
            let card = cards[index]
            let width = widths[index]
            let baseX = right - width
            let currentX = card === newCard ? windowWidth + 10 : (card.layer.presentation()?.position.x ?? baseX)
            card.size(width: width, scale: panel.backingScaleFactor)
            card.style(depth: cards.count - index - 1, opacity: opacity)
            card.move(to: baseX, initialX: currentX, now: now, lifetime: lifetime, reduceMotion: reduceMotion)
            if refreshFade { card.fade(age: now - card.born, lifetime: lifetime) }
            right = baseX - gap
        }
    }

    private func scheduleExpiry() {
        guard let first = cards.first else { clear(); return }
        let delay = max(0, first.born + lifetime - CACurrentMediaTime())
        let date = Date(timeIntervalSinceNow: delay)
        if let expiry, abs(expiry.fireDate.timeIntervalSince(date)) < 0.002 { return }
        expiry?.invalidate()
        let timer = Timer(fire: date, interval: 0, repeats: false) { [weak self] _ in
            guard let self else { return }
            self.expiry = nil
            self.prune(at: CACurrentMediaTime())
            self.scheduleExpiry()
        }
        expiry = timer
        RunLoop.main.add(timer, forMode: .common)
    }
}
