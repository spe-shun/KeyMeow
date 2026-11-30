import AppKit
import Carbon.HIToolbox
import CoreGraphics

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let displayName = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? "KeyMeow"
    private let overlay = RibbonOverlay()
    private let monitor = KeyboardMonitor()
    private let defaults = UserDefaults.standard
    private let menu = NSMenu()
    private var statusItem: NSStatusItem?
    private var listening = false
    private var authorized = false
    private var awake = true
    private var sessionActive = true
    private var previewStep: DispatchWorkItem?
    private lazy var settingsWindow = SettingsWindow()
    private var accessWindow: InputAccessWindow?
    private var accessTimer: Timer?
    private var accessOpeningDeadline = Date.distantPast

    private enum Preference: String {
        case limit, lifetime, opacity

        var choices: [Int] {
            switch self {
            case .limit: return [2, 3, 4, 5]
            case .lifetime: return [1, 2, 3, 5]
            case .opacity: return [30, 50, 70, 85, 95]
            }
        }

        var initial: Int {
            switch self {
            case .limit: return 4
            case .lifetime: return 3
            case .opacity: return 70
            }
        }

        var title: String {
            switch self {
            case .limit: return String(localized: "Maximum Key Groups")
            case .lifetime: return String(localized: "Display Duration")
            case .opacity: return String(localized: "Keycap Opacity")
            }
        }

        func display(_ value: Int) -> String {
            switch self {
            case .limit:
                return String.localizedStringWithFormat(NSLocalizedString("%ld key groups", comment: "Maximum visible key groups"), value)
            case .lifetime:
                return String.localizedStringWithFormat(NSLocalizedString("%ld seconds", comment: "Time each group stays on screen"), value)
            case .opacity: return (Double(value) / 100).formatted(.percent)
            }
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        menu.delegate = self
        menu.autoenablesItems = false
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem = item
        item.menu = menu
        monitor.onKey = { [weak self] label, isRepeat in
            guard let self else { return }
            if self.previewStep != nil { self.clearDisplay() }
            self.overlay.show(label, isRepeat: isRepeat)
        }
        monitor.onClear = { [weak self] in self?.clearDisplay() }
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(self, selector: #selector(workspaceChanged(_:)), name: NSWorkspace.didActivateApplicationNotification, object: nil)
        workspace.addObserver(self, selector: #selector(workspaceChanged(_:)), name: NSWorkspace.willSleepNotification, object: nil)
        workspace.addObserver(self, selector: #selector(workspaceChanged(_:)), name: NSWorkspace.didWakeNotification, object: nil)
        workspace.addObserver(self, selector: #selector(workspaceChanged(_:)), name: NSWorkspace.sessionDidResignActiveNotification, object: nil)
        workspace.addObserver(self, selector: #selector(workspaceChanged(_:)), name: NSWorkspace.sessionDidBecomeActiveNotification, object: nil)
        applyPreferences()
        refreshCapture()
        if ProcessInfo.processInfo.arguments.contains(SettingsWindow.reopenArgument) {
            showSettings()
        } else if !authorized && !paused && !defaults.bool(forKey: "didShowInputAccessGuide") {
            showAccessGuide()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        endAccessGuide()
        monitor.stop()
        clearDisplay()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if accessWindow != nil {
            showAccessGuide()
        } else if settingsWindow.isVisible {
            showSettings()
        } else {
            statusItem?.button?.performClick(nil)
        }
        return false
    }

    @objc private func workspaceChanged(_ note: Notification) {
        switch note.name {
        case NSWorkspace.willSleepNotification: awake = false
        case NSWorkspace.didWakeNotification: awake = true
        case NSWorkspace.sessionDidResignActiveNotification: sessionActive = false
        case NSWorkspace.sessionDidBecomeActiveNotification: sessionActive = true
        default: break
        }
        if !awake || !sessionActive || IsSecureEventInputEnabled() { clearDisplay() }
        if !awake || !sessionActive { endAccessGuide() }
        refreshCapture()
        positionAccessGuide()
    }

    private var paused: Bool { defaults.bool(forKey: "paused") }

    private func refreshCapture() {
        authorized = CGPreflightListenEventAccess()
        if authorized && accessWindow != nil { endAccessGuide() }
        let shouldListen = authorized && !paused && awake && sessionActive
        if shouldListen && (!listening || !monitor.isRunning) {
            listening = monitor.start()
        } else if !shouldListen && listening {
            monitor.stop()
            listening = false
            clearDisplay()
        }
        if let button = statusItem?.button {
            let state: String
            if paused {
                state = String(localized: "Paused")
            } else if listening {
                state = String(localized: "Showing keystrokes")
            } else if authorized {
                state = String(localized: "Input monitoring is inactive")
            } else {
                state = String(localized: "Waiting for Input Monitoring permission")
            }
            let toolTip = String(localized: "\(displayName) · \(state)")
            guard button.toolTip != toolTip else { return }
            button.image = paused ? StatusIcon.paused : StatusIcon.active
            button.setAccessibilityLabel(String(localized: "\(displayName), \(state)"))
            button.imagePosition = .imageLeading
            button.title = !authorized && !paused ? " " + String(localized: "Enable Keystroke Display") : ""
            button.toolTip = toolTip
        }
    }

    private func value(_ preference: Preference) -> Int {
        let stored = defaults.integer(forKey: preference.rawValue)
        return preference.choices.contains(stored) ? stored : preference.initial
    }

    private var theme: RibbonTheme {
        defaults.string(forKey: "theme").flatMap(RibbonTheme.init(rawValue:)) ?? .original
    }

    private var position: RibbonPosition {
        defaults.string(forKey: "position").flatMap(RibbonPosition.init(rawValue:)) ?? .initial
    }

    private func applyPreferences() {
        overlay.configure(limit: value(.limit), lifetime: TimeInterval(value(.lifetime)),
                          opacity: CGFloat(value(.opacity)) / 100, theme: theme, position: position)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        guard menu === self.menu else { return }
        refreshCapture()
        menu.removeAllItems()
        if !authorized {
            add(String(localized: "Allow Input Monitoring…"), action: #selector(showAccessGuide))
        } else {
            add(String(localized: "Input Monitoring Settings…"), action: #selector(showAccessGuide))
            if !paused && !listening {
                add(String(localized: "Restart Input Monitoring"), action: #selector(retry))
            }
        }
        if authorized || paused {
            let title = paused ? String(localized: "Resume Showing Keystrokes") : String(localized: "Pause Showing Keystrokes")
            add(title, action: #selector(togglePause))
        }
        add(String(localized: "Preview Keystrokes"), action: #selector(preview))
        menu.addItem(.separator())
        addChoiceMenu(String(localized: "Theme"), choices: RibbonTheme.allCases.map { ($0.title, $0.rawValue) },
                      selected: theme.rawValue, action: #selector(changeTheme(_:)))
        addChoiceMenu(String(localized: "Overlay Position"), choices: RibbonPosition.allCases.map { ($0.title, $0.rawValue) },
                      selected: position.rawValue, action: #selector(changePosition(_:)))
        for preference in [Preference.limit, .lifetime, .opacity] {
            let parent = NSMenuItem(title: preference.title, action: nil, keyEquivalent: "")
            let options = NSMenu(title: preference.title)
            for choice in preference.choices {
                let option = NSMenuItem(title: preference.display(choice), action: #selector(changeSetting(_:)), keyEquivalent: "")
                option.target = self
                option.representedObject = preference.rawValue
                option.tag = choice
                option.state = choice == value(preference) ? .on : .off
                options.addItem(option)
            }
            parent.submenu = options
            menu.addItem(parent)
        }
        menu.addItem(.separator())
        add(String(localized: "Settings…"), action: #selector(showSettings), key: ",")
        add(String(localized: "Quit \(displayName)"), action: #selector(quit), key: "q")
    }

    private func add(_ title: String, action: Selector, key: String = "") {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        menu.addItem(item)
    }

    private func addChoiceMenu(_ title: String, choices: [(title: String, value: String)],
                               selected: String, action: Selector) {
        let options = NSMenu(title: title)
        for choice in choices {
            let item = NSMenuItem(title: choice.title, action: action, keyEquivalent: "")
            item.target = self
            item.representedObject = choice.value
            item.state = choice.value == selected ? .on : .off
            options.addItem(item)
        }
        menu.addItem(withTitle: title, action: nil, keyEquivalent: "").submenu = options
    }

    @objc private func changeTheme(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let choice = RibbonTheme(rawValue: raw) else { return }
        defaults.set(choice.rawValue, forKey: "theme")
        applyPreferences()
    }

    @objc private func changePosition(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let choice = RibbonPosition(rawValue: raw) else { return }
        defaults.set(choice.rawValue, forKey: "position")
        applyPreferences()
    }

    @objc private func changeSetting(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let preference = Preference(rawValue: raw),
              preference.choices.contains(sender.tag) else { return }
        defaults.set(sender.tag, forKey: raw)
        applyPreferences()
    }

    @objc private func togglePause() {
        defaults.set(!paused, forKey: "paused")
        clearDisplay()
        refreshCapture()
    }

    @objc private func retry() { refreshCapture() }

    @objc private func showSettings() {
        endAccessGuide()
        settingsWindow.present()
    }

    @objc private func showAccessGuide() {
        let privacyPane = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")!
        guard NSWorkspace.shared.open(privacyPane) else {
            endAccessGuide()
            let alert = NSAlert()
            alert.messageText = String(localized: "Open Input Monitoring in System Settings")
            alert.informativeText = String(localized: "Go to Privacy & Security → Input Monitoring, then click + to add KeyMeow.")
            alert.runModal()
            return
        }
        refreshCapture()
        guard !authorized else { return }
        // Launch Services can finish opening the URL before Settings creates its window.
        accessOpeningDeadline = Date().addingTimeInterval(15)
        if accessWindow == nil {
            accessWindow = InputAccessWindow()
            let timer = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in
                self?.refreshCapture()
                self?.positionAccessGuide()
            }
            timer.tolerance = 0.05
            accessTimer = timer
            RunLoop.main.add(timer, forMode: .common)
        }
        positionAccessGuide()
    }

    private func positionAccessGuide() {
        guard let guide = accessWindow else { return }
        if let frame = InputSettingsAnchor.currentFrame(preferredSize: InputAccessWindow.preferredSize) {
            if !guide.isVisible { defaults.set(true, forKey: "didShowInputAccessGuide") }
            guide.show(at: frame)
        } else if guide.isVisible || Date() >= accessOpeningDeadline {
            endAccessGuide()
        }
    }

    private func endAccessGuide() {
        accessTimer?.invalidate()
        accessTimer = nil
        accessWindow?.close()
        accessWindow = nil
    }

    // A bounded sequence also lets people try the overlay before granting access.
    @objc func preview() {
        clearDisplay()
        let sequence: [(TimeInterval, String)] = [
            (0.12, "F14"), (0.72, "⌘ K"), (0.54, "→"), (0.15, "→"), (0.15, "→"), (0.15, "→"),
            (0.28, "⇧ ⌘ P"), (0.57, "↩"), (0.82, "⌥ ←"), (0.8, "F14")
        ]
        func schedule(_ index: Int) {
            guard index < sequence.count else { previewStep = nil; return }
            let (delay, label) = sequence[index]
            let step = DispatchWorkItem { [weak self] in
                guard let self else { return }
                self.overlay.show(label, isRepeat: false)
                schedule(index + 1)
            }
            previewStep = step
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: step)
        }
        schedule(0)
    }

    private func clearDisplay() {
        previewStep?.cancel()
        previewStep = nil
        overlay.clear()
    }

    @objc private func quit() { NSApp.terminate(nil) }
}
