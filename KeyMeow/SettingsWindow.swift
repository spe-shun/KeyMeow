import AppKit

private final class SettingsTabs: NSTabViewController {
    override func tabView(_ tabView: NSTabView, didSelect tabViewItem: NSTabViewItem?) {
        super.tabView(tabView, didSelect: tabViewItem)
        guard let size = tabViewItem?.viewController?.preferredContentSize, let window = view.window else { return }
        window.setContentSize(size)
    }
}

final class SettingsWindow: NSWindowController {
    static let reopenArgument = "--show-settings"

    private let languages = [
        (code: "en", name: "English"), (code: "zh-Hans", name: "简体中文"),
        (code: "zh-Hant", name: "繁體中文"), (code: "ja", name: "日本語")
    ]
    private var preferences: DisplayPreferences
    private let onChange: (DisplayPreferences) -> Void
    private let onPreview: () -> Void
    private let onTogglePause: () -> Void
    private let onAllowInput: () -> Void
    private let themePicker = ThemePicker()
    private let positionPicker = NSPopUpButton()
    private let limitPicker = NSPopUpButton()
    private let lifetimePicker = NSPopUpButton()
    private lazy var opacityControl = OpacityControl(value: preferences.opacity) { [weak self] value in
        self?.change(\.opacity, to: value)
    }
    private let languagePicker = NSPopUpButton()
    private let apply = NSButton()
    private let allow = NSButton()
    private let pause = NSButton()
    var isVisible: Bool { window?.isVisible == true }

    init(preferences: DisplayPreferences, onChange: @escaping (DisplayPreferences) -> Void,
         onPreview: @escaping () -> Void, onTogglePause: @escaping () -> Void, onAllowInput: @escaping () -> Void) {
        self.preferences = preferences
        self.onChange = onChange
        self.onPreview = onPreview
        self.onTogglePause = onTogglePause
        self.onAllowInput = onAllowInput
        let window = NSWindow(contentRect: .zero, styleMask: [.titled, .closable],
                              backing: .buffered, defer: false)
        super.init(window: window)
        window.title = String(localized: "Settings")
        window.isReleasedWhenClosed = false
        window.toolbarStyle = .preference
        let tabs = SettingsTabs()
        tabs.tabStyle = .toolbar
        tabs.transitionOptions = []
        let gallery = themePage()
        let themes = page(title: String(localized: "Theme"), symbol: "paintpalette",
                          stack: gallery, height: gallery.fittingSize.height + 36)
        tabs.addTabViewItem(themes)
        tabs.addTabViewItem(page(title: String(localized: "Display"), symbol: "display",
                                 stack: displayPage(), height: 235))
        tabs.addTabViewItem(page(title: String(localized: "General"), symbol: "gearshape",
                                 stack: generalPage(), height: 285))
        window.contentViewController = tabs
        tabs.selectedTabViewItemIndex = 0
        window.setContentSize(themes.viewController!.preferredContentSize)
        update(preferences)
        window.center()
    }

    required init?(coder: NSCoder) { nil }

    func update(_ preferences: DisplayPreferences) {
        self.preferences = preferences
        themePicker.select(preferences.theme)
        positionPicker.selectItem(at: RibbonPosition.allCases.firstIndex(of: preferences.position)!)
        limitPicker.selectItem(withTag: preferences.limit)
        lifetimePicker.selectItem(withTag: preferences.lifetime)
        opacityControl.setValue(preferences.opacity)
    }

    func setCaptureState(authorized: Bool, paused: Bool) {
        allow.isHidden = authorized
        pause.isHidden = !authorized && !paused
        pause.title = paused ? String(localized: "Resume Showing Keystrokes") : String(localized: "Pause Showing Keystrokes")
    }

    func present() {
        if !isVisible { selectCurrentLanguage() }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    private func change<T: Equatable>(_ keyPath: WritableKeyPath<DisplayPreferences, T>, to value: T) {
        guard preferences[keyPath: keyPath] != value else { return }
        var updated = preferences
        updated[keyPath: keyPath] = value
        onChange(updated)
    }

    private func page(title: String, symbol: String, stack: NSStackView, height: CGFloat) -> NSTabViewItem {
        let controller = NSViewController()
        controller.title = title
        controller.view = NSView(frame: .zero)
        controller.preferredContentSize = NSSize(width: 664, height: height)
        controller.view.addSubview(stack)
        stack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: controller.view.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: controller.view.trailingAnchor, constant: -24),
            stack.topAnchor.constraint(equalTo: controller.view.topAnchor, constant: 18)
        ])
        let tab = NSTabViewItem(viewController: controller)
        tab.label = title
        tab.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        return tab
    }

    private func column(_ views: [NSView], spacing: CGFloat = 12) -> NSStackView {
        let stack = NSStackView(views: views)
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = spacing
        return stack
    }

    private func previewButton() -> NSButton {
        let button = NSButton(title: String(localized: "Preview Keystrokes"), target: self, action: #selector(preview))
        button.bezelStyle = .rounded
        return button
    }

    private func themePage() -> NSStackView {
        themePicker.onChange = { [weak self] theme in self?.change(\.theme, to: theme) }
        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        let contentHeight = themePicker.fittingSize.height
        let screenHeight = window?.screen?.visibleFrame.height ?? NSScreen.main?.visibleFrame.height ?? 800
        scroll.heightAnchor.constraint(equalToConstant: min(contentHeight, max(120, screenHeight - 170))).isActive = true
        scroll.documentView = themePicker
        themePicker.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            themePicker.leadingAnchor.constraint(equalTo: scroll.contentView.leadingAnchor),
            themePicker.topAnchor.constraint(equalTo: scroll.contentView.topAnchor),
            themePicker.widthAnchor.constraint(equalTo: scroll.contentView.widthAnchor)
        ])
        let stack = column([scroll, previewButton()])
        scroll.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        return stack
    }

    private func displayPage() -> NSStackView {
        for position in RibbonPosition.allCases {
            positionPicker.addItem(withTitle: position.title)
        }
        for value in DisplayPreferences.limits {
            let format = NSLocalizedString("%ld key groups", comment: "Maximum visible key groups")
            limitPicker.addItem(withTitle: String.localizedStringWithFormat(format, value))
            limitPicker.lastItem?.tag = value
        }
        for value in DisplayPreferences.lifetimes {
            let format = NSLocalizedString("%ld seconds", comment: "Time each group stays on screen")
            lifetimePicker.addItem(withTitle: String.localizedStringWithFormat(format, value))
            lifetimePicker.lastItem?.tag = value
        }
        positionPicker.target = self
        positionPicker.action = #selector(changePosition)
        limitPicker.target = self
        limitPicker.action = #selector(changeLimit)
        lifetimePicker.target = self
        lifetimePicker.action = #selector(changeLifetime)
        opacityControl.widthAnchor.constraint(equalToConstant: 302).isActive = true
        let stack = column([
            setting(String(localized: "Overlay Position"), control: positionPicker),
            setting(String(localized: "Maximum Key Groups"), control: limitPicker),
            setting(String(localized: "Display Duration"), control: lifetimePicker),
            setting(String(localized: "Keycap Opacity"), control: opacityControl),
            previewButton()
        ])
        return stack
    }

    private func setting(_ title: String, control: NSView) -> NSStackView {
        let label = NSTextField(labelWithString: title)
        label.font = .systemFont(ofSize: NSFont.systemFontSize, weight: .medium)
        label.widthAnchor.constraint(equalToConstant: 180).isActive = true
        control.setAccessibilityLabel(title)
        let row = NSStackView(views: [label, control])
        row.alignment = .centerY
        row.spacing = 16
        return row
    }

    private func generalPage() -> NSStackView {
        languagePicker.setAccessibilityLabel(String(localized: "Language"))
        languagePicker.addItem(withTitle: String(localized: "Follow System"))
        for language in languages {
            languagePicker.addItem(withTitle: language.name)
            languagePicker.lastItem?.representedObject = language.code
        }
        languagePicker.target = self
        languagePicker.action = #selector(selectionChanged)
        apply.title = String(localized: "Apply and Reopen")
        apply.bezelStyle = .rounded
        apply.target = self
        apply.action = #selector(applyLanguage)
        let language = NSStackView(views: [languagePicker, apply])
        language.alignment = .centerY

        allow.title = String(localized: "Allow Input Monitoring…")
        allow.bezelStyle = .rounded
        allow.target = self
        allow.action = #selector(allowInput)
        pause.bezelStyle = .rounded
        pause.target = self
        pause.action = #selector(togglePause)
        let capture = NSStackView(views: [allow, pause])
        capture.alignment = .centerY

        let separator = NSBox()
        separator.boxType = .separator
        let icon = NSImageView(image: NSApp.applicationIconImage)
        icon.imageScaling = .scaleProportionallyUpOrDown
        icon.setAccessibilityElement(false)
        let heading = NSTextField(labelWithString: String(localized: "About KeyMeow"))
        heading.font = .systemFont(ofSize: 16, weight: .semibold)
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        let versionLabel = NSTextField(labelWithString: String(localized: "Version \(version)"))
        versionLabel.textColor = .secondaryLabelColor
        let author = "spe-shun"
        let authorLabel = NSTextField(labelWithString: String(localized: "Author: \(author)"))
        authorLabel.textColor = .secondaryLabelColor
        let about = NSStackView(views: [icon, column([heading, versionLabel, authorLabel], spacing: 2)])
        about.alignment = .centerY
        about.spacing = 10
        let description = NSTextField(wrappingLabelWithString:
            String(localized: "Show keystrokes and shortcuts on screen during presentations and recordings."))
        let link = NSButton(title: String(localized: "View on GitHub"), target: self, action: #selector(openProject))
        link.isBordered = false
        link.contentTintColor = .linkColor
        link.setAccessibilityRole(.link)

        let stack = column([setting(String(localized: "Language"), control: language), capture, separator, about, description, link])
        stack.setCustomSpacing(18, after: capture)
        stack.setCustomSpacing(16, after: separator)
        description.preferredMaxLayoutWidth = 608
        NSLayoutConstraint.activate([
            separator.widthAnchor.constraint(equalTo: stack.widthAnchor),
            description.widthAnchor.constraint(equalTo: stack.widthAnchor),
            icon.widthAnchor.constraint(equalToConstant: 42),
            icon.heightAnchor.constraint(equalTo: icon.widthAnchor)
        ])
        return stack
    }

    @objc private func changePosition() { change(\.position, to: RibbonPosition.allCases[positionPicker.indexOfSelectedItem]) }
    @objc private func changeLimit() { change(\.limit, to: limitPicker.selectedTag()) }
    @objc private func changeLifetime() { change(\.lifetime, to: lifetimePicker.selectedTag()) }
    @objc private func preview() { onPreview() }
    @objc private func togglePause() { onTogglePause() }
    @objc private func allowInput() { onAllowInput() }

    // Read just this application's persistent domain. The search list also includes global languages.
    private var storedLanguages: [String]? {
        guard let id = Bundle.main.bundleIdentifier else { return nil }
        return UserDefaults.standard.persistentDomain(forName: id)?["AppleLanguages"] as? [String]
    }

    private var currentCode: String? {
        guard let storedLanguages, !storedLanguages.isEmpty else { return nil }
        return Bundle.preferredLocalizations(from: languages.map(\.code), forPreferences: storedLanguages).first
    }

    private func selectCurrentLanguage() {
        let code = currentCode
        if let item = languagePicker.itemArray.first(where: { $0.representedObject as? String == code }) {
            languagePicker.select(item)
        }
        selectionChanged()
    }

    @objc private func selectionChanged() {
        let selected = languagePicker.selectedItem?.representedObject as? String
        apply.isEnabled = selected != currentCode
    }

    @objc private func applyLanguage() {
        let previous = storedLanguages
        let defaults = UserDefaults.standard
        if let selected = languagePicker.selectedItem?.representedObject as? String {
            defaults.set([selected], forKey: "AppleLanguages")
        } else {
            defaults.removeObject(forKey: "AppleLanguages")
        }
        defaults.synchronize()
        languagePicker.isEnabled = false
        apply.isEnabled = false
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        configuration.arguments = [Self.reopenArgument]
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration) { _, error in
            DispatchQueue.main.async {
                if let error {
                    defaults.set(previous, forKey: "AppleLanguages")
                    self.languagePicker.isEnabled = true
                    self.selectionChanged()
                    NSApp.presentError(error)
                } else {
                    NSApp.terminate(nil)
                }
            }
        }
    }

    @objc private func openProject() {
        if let url = URL(string: "https://github.com/spe-shun/KeyMeow") {
            NSWorkspace.shared.open(url)
        }
    }
}
