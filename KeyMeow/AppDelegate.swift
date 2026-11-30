import AppKit
import Carbon.HIToolbox
import CoreGraphics

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let displayName = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? "KeyMeow"
    private let overlay = RibbonOverlay()
    private let monitor = KeyboardMonitor()
    private let defaults = UserDefaults.standard
    private var preferences = DisplayPreferences()
    private let menu = NSMenu()
    private var statusItem: NSStatusItem?
    private var listening = false
    private var authorized = false
    private var awake = true
    private var sessionActive = true
    private var previewStep: DispatchWorkItem?
    private var settingsWindow: SettingsWindow?
    private weak var menuOpacityControl: OpacityControl?
    private var accessWindow: InputAccessWindow?
    private var accessTimer: Timer?
    private var accessOpeningDeadline = Date.distantPast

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
        } else if settingsWindow?.isVisible == true {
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
        settingsWindow?.setCaptureState(authorized: authorized, paused: paused)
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

    private func applyPreferences() {
        overlay.configure(limit: preferences.limit, lifetime: TimeInterval(preferences.lifetime),
                          opacity: KeycapOpacity.fraction(preferences.opacity),
                          theme: preferences.theme, position: preferences.position)
    }

    private func changePreferences(_ updated: DisplayPreferences) {
        let previous = preferences
        guard updated != previous else { return }
        updated.saveChanges(from: previous, in: defaults)
        preferences = updated
        if updated.theme != previous.theme || updated.position != previous.position ||
            updated.limit != previous.limit || updated.lifetime != previous.lifetime {
            applyPreferences()
        } else {
            overlay.setOpacity(updated.opacity)
        }
        settingsWindow?.update(updated)
        menuOpacityControl?.setValue(updated.opacity)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        guard menu === self.menu else { return }
        refreshCapture()
        menu.removeAllItems()
        if !authorized {
            add(String(localized: "Allow Input Monitoring…"), action: #selector(showAccessGuide))
        } else if !paused && !listening {
            add(String(localized: "Restart Input Monitoring"), action: #selector(retry))
        }
        if authorized || paused {
            let title = paused ? String(localized: "Resume Showing Keystrokes") : String(localized: "Pause Showing Keystrokes")
            add(title, action: #selector(togglePause))
        }
        add(String(localized: "Preview Keystrokes"), action: #selector(preview))
        menu.addItem(.separator())
        addThemeMenu()
        let opacityTitle = String(localized: "Keycap Opacity")
        let control = OpacityControl(value: preferences.opacity) { [weak self] value in
            guard let self else { return }
            var updated = self.preferences
            updated.opacity = value
            self.changePreferences(updated)
        }
        menuOpacityControl = control
        let sliderItem = NSMenuItem(title: opacityTitle, action: nil, keyEquivalent: "")
        sliderItem.view = control
        let submenu = NSMenu(title: opacityTitle)
        submenu.autoenablesItems = false
        submenu.addItem(sliderItem)
        menu.addItem(withTitle: opacityTitle, action: nil, keyEquivalent: "").submenu = submenu
        menu.addItem(.separator())
        add(String(localized: "Settings…"), action: #selector(showSettings), key: ",")
        add(String(localized: "Quit \(displayName)"), action: #selector(quit), key: "q")
    }

    private func add(_ title: String, action: Selector, key: String = "") {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        menu.addItem(item)
    }

    private func addThemeMenu() {
        let title = String(localized: "Theme")
        let options = NSMenu(title: title)
        options.autoenablesItems = false
        func addGroup(_ name: String, themes: [RibbonTheme]) {
            if #available(macOS 14.0, *) {
                options.addItem(.sectionHeader(title: name))
            } else {
                let heading = options.addItem(withTitle: name, action: nil, keyEquivalent: "")
                heading.isEnabled = false
            }
            for theme in themes {
                let item = NSMenuItem(title: theme.title, action: #selector(changeTheme(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = theme.rawValue
                item.state = theme == preferences.theme ? .on : .off
                options.addItem(item)
            }
        }
        addGroup(String(localized: "Standard"), themes: RibbonTheme.standardThemes)
        options.addItem(.separator())
        addGroup(String(localized: "Cats"), themes: RibbonTheme.catThemes)
        menu.addItem(withTitle: title, action: nil, keyEquivalent: "").submenu = options
    }

    @objc private func changeTheme(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let choice = RibbonTheme(rawValue: raw) else { return }
        var updated = preferences
        updated.theme = choice
        changePreferences(updated)
    }

    @objc private func togglePause() {
        defaults.set(!paused, forKey: "paused")
        clearDisplay()
        refreshCapture()
    }

    @objc private func retry() { refreshCapture() }

    @objc private func showSettings() {
        endAccessGuide()
        if settingsWindow == nil {
            settingsWindow = SettingsWindow(preferences: preferences,
                onChange: { [weak self] in self?.changePreferences($0) },
                onPreview: { [weak self] in self?.preview() },
                onTogglePause: { [weak self] in self?.togglePause() },
                onAllowInput: { [weak self] in self?.showAccessGuide() })
        }
        settingsWindow?.update(preferences)
        refreshCapture()
        settingsWindow?.present()
    }

    @objc private func showAccessGuide() {
        refreshCapture()
        guard !authorized else { return }
        let privacyPane = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")!
        guard NSWorkspace.shared.open(privacyPane) else {
            endAccessGuide()
            let alert = NSAlert()
            alert.messageText = String(localized: "Open Input Monitoring in System Settings")
            alert.informativeText = String(localized: "Go to Privacy & Security → Input Monitoring, then click + to add KeyMeow.")
            alert.runModal()
            return
        }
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
            (0.12, KeyGlyph.launchpad.rawValue), (0.72, KeyGlyph.missionControl.rawValue),
            (0.54, "→"), (0.15, "→"), (0.15, "→"), (0.15, "→"),
            (0.28, "⌘ K"), (0.57, "⌘ \(KeyGlyph.space.rawValue)"), (0.82, KeyGlyph.volumeUp.rawValue), (0.8, "F14")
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
