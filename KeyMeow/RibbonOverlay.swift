import AppKit
import QuartzCore

private final class RibbonPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Call on the main thread. Idle state has no visible window, timers or animations.
final class RibbonOverlay: NSObject {
    private var panel: RibbonPanel?
    private let canvas = NSView()
    private var cards: [KeycapLayer] = []
    private var expiry: Timer?
    private var limit = 4
    private var lifetime: TimeInterval = 3
    private var opacity = KeycapOpacity.fraction(KeycapOpacity.initial)
    private var theme: RibbonTheme = .initial
    private var position: RibbonPosition = .initial

    override init() {
        super.init()
        NotificationCenter.default.addObserver(self, selector: #selector(displayChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    deinit {
        expiry?.invalidate()
        NotificationCenter.default.removeObserver(self)
    }

    func setOpacity(_ percent: Int) {
        opacity = KeycapOpacity.fraction(percent)
        for (index, card) in cards.enumerated() {
            card.style(depth: cards.count - index - 1, opacity: opacity, theme: theme)
        }
    }

    func configure(limit: Int, lifetime: TimeInterval, opacity: CGFloat, theme: RibbonTheme, position: RibbonPosition) {
        self.theme = theme
        self.position = position
        self.limit = max(1, min(8, limit))
        self.lifetime = max(0.5, min(10, lifetime))
        self.opacity = max(KeycapOpacity.fraction(KeycapOpacity.range.lowerBound), min(1, opacity))
        guard !cards.isEmpty else { return }
        let now = CACurrentMediaTime()
        prune(at: now)
        guard !cards.isEmpty else { clear(); return }
        if let panel, let screen = targetScreen { place(panel, on: screen) }
        update(at: now, refreshFade: true)
        scheduleExpiry()
    }

    func show(_ label: String, isRepeat: Bool) {
        guard !label.isEmpty, let screen = targetScreen else { return }
        let now = CACurrentMediaTime()
        let previousCount = cards.count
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
            if last.idealWidth != oldWidth || oldFrame != panel.frame || previousCount != cards.count {
                update(at: now)
            }
        } else {
            let card = KeycapLayer(label: label, now: now, theme: theme)
            cards.append(card)
            prune(at: now)
            canvas.addSubview(card.view)
            card.fade(age: 0, lifetime: lifetime)
            update(at: now, newCard: card)
        }
        if !panel.isVisible { panel.orderFrontRegardless() }
        scheduleExpiry()
    }

    func clear() {
        expiry?.invalidate()
        expiry = nil
        for card in cards { card.view.removeFromSuperview() }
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
        window.animationBehavior = .none
        window.isReleasedWhenClosed = false
        window.isOpaque = false
        window.hasShadow = false
        window.backgroundColor = .clear
        window.ignoresMouseEvents = true
        window.hidesOnDeactivate = false
        window.level = .statusBar
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        canvas.wantsLayer = true
        window.contentView = canvas
        panel = window
        return window
    }

    private func place(_ panel: NSPanel, on screen: NSScreen) {
        let frame = position.panelFrame(in: screen.visibleFrame)
        if panel.frame != frame { panel.setFrame(frame, display: false) }
    }

    @objc private func displayChanged() {
        guard !cards.isEmpty, let panel, let screen = targetScreen else { return }
        place(panel, on: screen)
        update(at: CACurrentMediaTime())
    }

    private func prune(at now: TimeInterval) {
        while let first = cards.first, cards.count > limit || now >= first.born + lifetime {
            cards.removeFirst().view.removeFromSuperview()
        }
    }

    private func update(at now: TimeInterval, newCard: KeycapLayer? = nil, refreshFade: Bool = false) {
        guard let panel, !cards.isEmpty else { return }
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let windowWidth = panel.frame.width
        let gap: CGFloat = 10
        // Reserve room for the final left drift and constrain unusually long key names.
        let available = max(1, windowWidth - 68 - 8 * lifetime - gap * CGFloat(cards.count - 1))
        var widths = cards.enumerated().map { index, card in
            card.style(depth: cards.count - index - 1, opacity: opacity, theme: theme)
            return card.idealWidth
        }
        var overflow = widths.reduce(0, +) - available
        // Cap the widest faces first so short keys keep their natural proportions.
        for index in widths.indices.sorted(by: { widths[$0] > widths[$1] }) where overflow > 0 {
            let shrink = min(overflow, max(0, widths[index] - cards[index].minimumWidth))
            widths[index] -= shrink
            overflow -= shrink
        }

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        let rowWidth = widths.reduce(0, +) + gap * CGFloat(cards.count - 1)
        var right = position.rightEdge(of: rowWidth, in: windowWidth, lifetime: lifetime)
        for index in cards.indices.reversed() {
            let card = cards[index]
            let width = widths[index]
            let baseX = right - width
            let currentX = card === newCard ? right + 36 : (card.layer.presentation()?.frame.minX ?? baseX)
            card.size(width: width, scale: panel.backingScaleFactor)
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
            let now = CACurrentMediaTime()
            self.prune(at: now)
            if !self.cards.isEmpty { self.update(at: now) }
            self.scheduleExpiry()
        }
        expiry = timer
        RunLoop.main.add(timer, forMode: .common)
    }
}
