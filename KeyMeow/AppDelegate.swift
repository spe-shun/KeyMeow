import AppKit
import Carbon.HIToolbox
import CoreGraphics

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let displayName = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? "奇喵 · KeyMeow"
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
            case .limit: return "最多显示"
            case .lifetime: return "最长停留"
            case .opacity: return "键帽不透明度"
            }
        }

        func display(_ value: Int) -> String {
            switch self {
            case .limit: return "\(value) 组"
            case .lifetime: return "\(value) 秒"
            case .opacity: return "\(value)%"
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
    }

    func applicationWillTerminate(_ notification: Notification) {
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        monitor.stop()
        clearDisplay()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        statusItem?.button?.performClick(nil)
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
        refreshCapture()
    }

    private var paused: Bool { defaults.bool(forKey: "paused") }

    private func refreshCapture() {
        authorized = CGPreflightListenEventAccess()
        let shouldListen = authorized && !paused && awake && sessionActive
        if shouldListen && (!listening || !monitor.isRunning) {
            listening = monitor.start()
        } else if !shouldListen && listening {
            monitor.stop()
            listening = false
            clearDisplay()
        }
        if let button = statusItem?.button {
            let state = paused ? "已暂停" : (listening ? "正在显示按键" : (authorized ? "监听尚未启动" : "等待输入监控权限"))
            let toolTip = displayName + " · " + state
            guard button.toolTip != toolTip else { return }
            button.image = paused ? StatusIcon.paused : StatusIcon.active
            button.setAccessibilityLabel(displayName + "，" + state)
            button.imagePosition = .imageLeading
            button.title = !authorized && !paused ? " 启用按键显示" : ""
            button.toolTip = toolTip
        }
    }

    private func value(_ preference: Preference) -> Int {
        let stored = defaults.integer(forKey: preference.rawValue)
        return preference.choices.contains(stored) ? stored : preference.initial
    }

    private var theme: RibbonTheme {
        defaults.string(forKey: "theme").flatMap(RibbonTheme.init(rawValue:)) ?? .glass
    }

    private var position: RibbonPosition {
        defaults.string(forKey: "position").flatMap(RibbonPosition.init(rawValue:)) ?? .bottomRight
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
            add("允许输入监控…", action: #selector(grantAccess))
        } else if !paused && !listening {
            add("重新启动监听", action: #selector(retry))
        }
        if authorized || paused {
            add(paused ? "恢复显示按键" : "暂停显示按键", action: #selector(togglePause))
        }
        add("预览按键效果", action: #selector(preview))
        menu.addItem(.separator())
        addChoiceMenu("主题", choices: RibbonTheme.allCases.map { ($0.title, $0.rawValue) },
                      selected: theme.rawValue, action: #selector(changeTheme(_:)))
        addChoiceMenu("浮层位置", choices: RibbonPosition.allCases.map { ($0.title, $0.rawValue) },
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
        add("退出" + displayName, action: #selector(quit), key: "q")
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

    @objc private func grantAccess() {
        if !CGRequestListenEventAccess(),
           let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") {
            NSWorkspace.shared.open(url)
        }
        refreshCapture()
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
