import AppKit

// AppKit exposes the slider cell as the accessibility element.
private final class OpacitySliderCell: NSSliderCell {
    private(set) var isExactAdjustment = false

    override func setAccessibilityValue(_ accessibilityValue: Any?) {
        isExactAdjustment = true
        defer { isExactAdjustment = false }
        super.setAccessibilityValue(accessibilityValue)
    }

    override func accessibilityPerformIncrement() -> Bool { step(1) }
    override func accessibilityPerformDecrement() -> Bool { step(-1) }

    private func step(_ delta: Int) -> Bool {
        guard isEnabled else { return false }
        setAccessibilityValue(min(Int(maxValue), max(Int(minValue), integerValue + delta)))
        return true
    }
}

/// A continuous slider with magnetic stops while dragging and single-percent keyboard steps.
private final class OpacitySlider: NSSlider {
    override class var cellClass: AnyClass? {
        get { OpacitySliderCell.self }
        set { super.cellClass = newValue }
    }

    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 123, 125: _ = cell?.accessibilityPerformDecrement()
        case 124, 126: _ = cell?.accessibilityPerformIncrement()
        default: super.keyDown(with: event)
        }
    }
}

final class OpacityControl: NSView {
    private let slider = OpacitySlider()
    private let readout = NSTextField(labelWithString: "")
    private let onChange: (Int) -> Void
    private var value: Int

    init(value: Int, onChange: @escaping (Int) -> Void) {
        self.value = value
        self.onChange = onChange
        super.init(frame: NSRect(x: 0, y: 0, width: 220, height: 36))

        slider.minValue = Double(KeycapOpacity.range.lowerBound)
        slider.maxValue = Double(KeycapOpacity.range.upperBound)
        slider.isContinuous = true
        slider.cell?.setAccessibilityLabel(String(localized: "Keycap Opacity"))
        slider.target = self
        slider.action = #selector(change)
        readout.alignment = .right
        readout.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        readout.setAccessibilityElement(false)
        for view in [slider as NSView, readout] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        readout.stringValue = 1.0.formatted(.percent)
        NSLayoutConstraint.activate([
            slider.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            slider.centerYAnchor.constraint(equalTo: centerYAnchor, constant: 2),
            readout.leadingAnchor.constraint(equalTo: slider.trailingAnchor, constant: 8),
            readout.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            readout.widthAnchor.constraint(equalToConstant: ceil(readout.intrinsicContentSize.width)),
            readout.centerYAnchor.constraint(equalTo: slider.centerYAnchor)
        ])
        setValue(value)
    }

    required init?(coder: NSCoder) { nil }

    override var intrinsicContentSize: NSSize { NSSize(width: 220, height: 36) }

    func setValue(_ value: Int) {
        self.value = min(KeycapOpacity.range.upperBound, max(KeycapOpacity.range.lowerBound, value))
        slider.integerValue = self.value
        let percent = (Double(self.value) / 100).formatted(.percent)
        readout.stringValue = percent
        slider.cell?.setAccessibilityValueDescription(percent)
    }

    @objc private func change() {
        // AppKit can deliver continuous pointer actions after mouseDown has returned.
        let exact = (slider.cell as? OpacitySliderCell)?.isExactAdjustment == true
        let next = exact ? Int(slider.doubleValue.rounded()) : KeycapOpacity.snapped(slider.doubleValue)
        let previous = value
        setValue(next)
        if value != previous { onChange(value) }
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard let cell = slider.cell as? NSSliderCell else { return }
        let travel = cell.barRect(flipped: slider.isFlipped).insetBy(
            dx: cell.knobRect(flipped: slider.isFlipped).width / 2, dy: 0)
        NSColor.secondaryLabelColor.setFill()
        for stop in KeycapOpacity.stops {
            let fraction = (CGFloat(stop) - slider.minValue) / (slider.maxValue - slider.minValue)
            let x = slider.frame.minX + travel.minX + fraction * travel.width
            NSRect(x: x.rounded() - 0.5, y: slider.frame.minY - 4, width: 1, height: 3).fill()
        }
    }
}
