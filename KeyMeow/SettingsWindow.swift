import AppKit

final class SettingsWindow: NSWindowController {
    static let reopenArgument = "--show-settings"

    private let languages = [
        (code: "en", name: "English"), (code: "zh-Hans", name: "简体中文"),
        (code: "zh-Hant", name: "繁體中文"), (code: "ja", name: "日本語")
    ]
    private let picker = NSPopUpButton()
    private let apply = NSButton()
    var isVisible: Bool { window?.isVisible == true }

    init() {
        let window = NSWindow(contentRect: .zero, styleMask: [.titled, .closable],
                              backing: .buffered, defer: false)
        super.init(window: window)
        window.title = String(localized: "Settings")
        window.isReleasedWhenClosed = false
        let content = makeContent()
        window.contentView = content
        window.setContentSize(content.fittingSize)
        window.center()
    }

    required init?(coder: NSCoder) { nil }

    func present() {
        if !isVisible { selectCurrentLanguage() }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    private func makeContent() -> NSView {
        let language = String(localized: "Language")
        let label = NSTextField(labelWithString: language)
        label.font = .boldSystemFont(ofSize: NSFont.systemFontSize)
        picker.setAccessibilityLabel(language)
        picker.addItem(withTitle: String(localized: "Follow System"))
        for language in languages {
            picker.addItem(withTitle: language.name)
            picker.lastItem?.representedObject = language.code
        }
        picker.target = self
        picker.action = #selector(selectionChanged)
        apply.title = String(localized: "Apply and Reopen")
        apply.bezelStyle = .rounded
        apply.target = self
        apply.action = #selector(applyLanguage)
        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let row = NSStackView(views: [label, spacer, picker, apply])
        row.alignment = .centerY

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
        let identity = NSStackView(views: [heading, versionLabel])
        identity.orientation = .vertical
        identity.alignment = .leading
        identity.spacing = 2
        let about = NSStackView(views: [icon, identity])
        about.alignment = .centerY
        about.spacing = 10

        let description = NSTextField(wrappingLabelWithString:
            String(localized: "Show keystrokes and shortcuts on screen during presentations and recordings."))
        let link = NSButton(title: String(localized: "View on GitHub"), target: self, action: #selector(openProject))
        link.isBordered = false
        link.contentTintColor = .linkColor
        link.setAccessibilityRole(.link)

        let stack = NSStackView(views: [row, separator, about, description, link])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        stack.edgeInsets = NSEdgeInsets(top: 20, left: 24, bottom: 20, right: 24)
        stack.setCustomSpacing(18, after: row)
        stack.setCustomSpacing(16, after: separator)
        let width: CGFloat = 410
        description.preferredMaxLayoutWidth = width
        NSLayoutConstraint.activate([
            row.widthAnchor.constraint(equalToConstant: width),
            separator.widthAnchor.constraint(equalTo: row.widthAnchor),
            description.widthAnchor.constraint(equalTo: row.widthAnchor),
            icon.widthAnchor.constraint(equalToConstant: 42),
            icon.heightAnchor.constraint(equalTo: icon.widthAnchor)
        ])
        return stack
    }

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
        if let item = picker.itemArray.first(where: { $0.representedObject as? String == code }) {
            picker.select(item)
        }
        selectionChanged()
    }

    @objc private func selectionChanged() {
        let selected = picker.selectedItem?.representedObject as? String
        apply.isEnabled = selected != currentCode
    }

    @objc private func applyLanguage() {
        let previous = storedLanguages
        let defaults = UserDefaults.standard
        if let selected = picker.selectedItem?.representedObject as? String {
            defaults.set([selected], forKey: "AppleLanguages")
        } else {
            defaults.removeObject(forKey: "AppleLanguages")
        }
        defaults.synchronize()
        picker.isEnabled = false
        apply.isEnabled = false
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        configuration.arguments = [Self.reopenArgument]
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration) { _, error in
            DispatchQueue.main.async {
                if let error {
                    defaults.set(previous, forKey: "AppleLanguages")
                    self.picker.isEnabled = true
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
