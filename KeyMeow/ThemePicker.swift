import AppKit

/// Each choice hosts the same keycap view as the overlay, with no movement or expiry timer.
private final class ThemeChoice: NSButton {
    let theme: RibbonTheme
    private let sample: KeycapLayer
    private let caption: NSTextField
    private let backdrop: CAGradientLayer?

    init(_ theme: RibbonTheme) {
        self.theme = theme
        let sampleLabel = theme.isCat ? "↩" : "⌘ K"
        sample = KeycapLayer(label: sampleLabel, now: 0, theme: theme)
        backdrop = theme.isCat ? nil : CAGradientLayer()
        caption = NSTextField(wrappingLabelWithString: theme.title)
        super.init(frame: .zero)
        title = ""
        isBordered = false
        setButtonType(.toggle)
        focusRingType = .exterior
        wantsLayer = true
        layer?.cornerRadius = 9
        layer?.cornerCurve = .continuous

        if let backdrop {
            backdrop.cornerRadius = 6
            backdrop.cornerCurve = .continuous
            backdrop.startPoint = CGPoint(x: 0.4, y: 0)
            backdrop.endPoint = CGPoint(x: 0.65, y: 1)
            backdrop.locations = [0, 0.54, 0.55, 1]
            layer?.addSublayer(backdrop)
        }

        caption.alignment = .center
        caption.maximumNumberOfLines = 2
        caption.font = .systemFont(ofSize: 12)
        caption.setAccessibilityElement(false)
        sample.style(depth: 0, opacity: 1, theme: theme)
        addSubview(sample.view)
        addSubview(caption)
        setAccessibilityRole(.radioButton)
        setAccessibilityLabel(theme.title)
        setAccessibilityChildren([])
        showSelection(false)
    }

    required init?(coder: NSCoder) { nil }

    override var intrinsicContentSize: NSSize { NSSize(width: theme.isCat ? 112 : 180, height: theme.isCat ? 103 : 105) }

    override func hitTest(_ point: NSPoint) -> NSView? {
        // Clicks on the sample and its caption both select this theme.
        super.hitTest(point).map { _ in self }
    }

    override func layout() {
        super.layout()
        sample.size(width: sample.idealWidth, scale: window?.backingScaleFactor ?? 2)
        // NSButton's coordinate system is flipped. Keep all samples on the same baseline.
        let inset: CGFloat = theme.isCat ? 1 : 4
        let previewY = isFlipped ? inset : bounds.height - KeycapLayer.height - inset
        if let backdrop {
            let height: CGFloat = 72
            backdrop.frame = CGRect(x: 4, y: isFlipped ? 4 : bounds.height - height - 4,
                                    width: bounds.width - 8, height: height)
        }
        sample.view.setFrameOrigin(NSPoint(x: round((bounds.width - sample.idealWidth) / 2), y: previewY))
        let captionWidth = bounds.width - 8
        caption.preferredMaxLayoutWidth = captionWidth
        let captionHeight = min(31, caption.fittingSize.height)
        let captionInset: CGFloat = theme.isCat ? 18 : 16
        let captionY = isFlipped ? bounds.height - captionInset - captionHeight / 2 : captionInset - captionHeight / 2
        caption.frame = NSRect(x: 4, y: round(captionY), width: captionWidth, height: captionHeight)
    }

    func showSelection(_ selected: Bool) {
        state = selected ? .on : .off
        setAccessibilityValue(NSNumber(value: selected))
        updateColors()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateColors()
    }

    private func updateColors() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            if let backdrop {
                let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                let top = dark ? NSColor(white: 0.25, alpha: 1) : NSColor(white: 0.94, alpha: 1)
                let tone = dark ? NSColor(srgbRed: 0.21, green: 0.25, blue: 0.28, alpha: 1)
                                : NSColor(srgbRed: 0.83, green: 0.87, blue: 0.89, alpha: 1)
                let base = dark ? NSColor(white: 0.18, alpha: 1) : NSColor(white: 0.90, alpha: 1)
                backdrop.colors = [top.cgColor, tone.cgColor, base.cgColor, top.cgColor]
            }
            let selected = state == .on
            layer?.backgroundColor = (selected ? NSColor.controlAccentColor.withAlphaComponent(0.09) : .controlBackgroundColor).cgColor
            layer?.borderColor = (selected ? NSColor.controlAccentColor : .separatorColor).cgColor
            layer?.borderWidth = selected ? 2 : 1
        }
    }
}

final class ThemePicker: NSStackView {
    private var choices = [ThemeChoice]()
    private var selectedChoice: ThemeChoice?
    var onChange: ((RibbonTheme) -> Void)?

    override var isFlipped: Bool { true }

    init() {
        super.init(frame: .zero)
        orientation = .vertical
        alignment = .leading
        spacing = 8
        addSection(String(localized: "Standard"), themes: RibbonTheme.standardThemes, columns: 3)
        setCustomSpacing(16, after: arrangedSubviews.last!)
        addSection(String(localized: "Cats"), themes: RibbonTheme.catThemes, columns: 5)
        setAccessibilityRole(.radioGroup)
        setAccessibilityLabel(String(localized: "Theme"))
    }

    private func addSection(_ title: String, themes: [RibbonTheme], columns: Int) {
        let heading = NSTextField(labelWithString: title)
        heading.font = .systemFont(ofSize: 13, weight: .semibold)
        heading.setContentHuggingPriority(.required, for: .horizontal)
        let rule = NSBox()
        rule.boxType = .separator
        rule.setAccessibilityElement(false)
        let header = NSStackView(views: [heading, rule])
        header.alignment = .centerY
        header.spacing = 9
        addArrangedSubview(header)
        header.widthAnchor.constraint(equalTo: widthAnchor).isActive = true

        for start in stride(from: 0, to: themes.count, by: columns) {
            let tiles = themes[start..<min(start + columns, themes.count)].map(ThemeChoice.init)
            let row = NSStackView(views: tiles)
            row.spacing = 8
            row.distribution = .fillEqually
            for tile in tiles {
                tile.target = self
                tile.action = #selector(selectChoice(_:))
            }
            for _ in tiles.count..<columns {
                let spacer = NSView()
                spacer.setAccessibilityElement(false)
                row.addArrangedSubview(spacer)
            }
            choices.append(contentsOf: tiles)
            addArrangedSubview(row)
            row.widthAnchor.constraint(equalTo: widthAnchor).isActive = true
        }
    }

    required init?(coder: NSCoder) { nil }

    func select(_ theme: RibbonTheme) {
        if let selectedChoice, selectedChoice.theme == theme {
            if selectedChoice.state != .on { selectedChoice.showSelection(true) }
            return
        }
        selectedChoice?.showSelection(false)
        selectedChoice = choices.first { $0.theme == theme }
        selectedChoice?.showSelection(true)
    }

    @objc private func selectChoice(_ sender: ThemeChoice) {
        // A second click on the active toggle must leave it selected.
        select(sender.theme)
        onChange?(sender.theme)
    }
}
