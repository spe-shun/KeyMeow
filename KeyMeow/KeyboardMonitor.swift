import AppKit
import Carbon.HIToolbox
import IOKit.hidsystem

/// Owns a passive event tap on the main run loop. Labels live only long enough to reach the overlay.
final class KeyboardMonitor {
    var onKey: ((String, Bool) -> Void)?
    var onClear: (() -> Void)?

    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var decoder = KeyLabelDecoder()
    private var generation = 0

    var isRunning: Bool {
        guard let tap else { return false }
        return CGEvent.tapIsEnabled(tap: tap)
    }

    @discardableResult
    func start() -> Bool {
        guard CGPreflightListenEventAccess() else {
            stop()
            return false
        }
        if isRunning { return true }
        stop()

        let keys = (CGEventMask(1) << CGEventType.keyDown.rawValue)
            | (CGEventMask(1) << CGEventType.flagsChanged.rawValue)
        let system = CGEventMask(1) << NSEvent.EventType.systemDefined.rawValue
        return install(events: keys | system) || install(events: keys)
    }

    private func install(events mask: CGEventMask) -> Bool {
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .listenOnly,
            eventsOfInterest: mask,
            callback: { _, type, event, context in
                if let context {
                    let monitor = Unmanaged<KeyboardMonitor>.fromOpaque(context).takeUnretainedValue()
                    monitor.receive(type, event)
                }
                return Unmanaged.passUnretained(event)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else { return false }
        guard let source = CFMachPortCreateRunLoopSource(nil, tap, 0) else {
            CFMachPortInvalidate(tap)
            return false
        }
        self.tap = tap
        self.source = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        guard isRunning else {
            stop()
            return false
        }
        return true
    }

    func stop() {
        if let tap { CFMachPortInvalidate(tap) }
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        tap = nil
        source = nil
        reset()
    }

    deinit {
        if let tap { CFMachPortInvalidate(tap) }
    }

    private func reset() {
        generation &+= 1
        decoder = KeyLabelDecoder()
        onClear?()
    }

    private func receive(_ type: CGEventType, _ event: CGEvent) {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            reset()
            if let tap, CGPreflightListenEventAccess() { CGEvent.tapEnable(tap: tap, enable: true) }
            return
        }
        guard !IsSecureEventInputEnabled() else {
            reset()
            return
        }
        guard let key = decoder.decode(type, event) else { return }
        let generation = self.generation
        // Window creation and layout must not delay returning the event to WindowServer.
        DispatchQueue.main.async { [weak self] in
            guard let self, self.generation == generation else { return }
            if IsSecureEventInputEnabled() {
                self.reset()
            } else {
                self.onKey?(key.label, key.isRepeat)
            }
        }
    }
}

struct KeyLabelDecoder {
    private static let modifiers: [(CGEventFlags, String)] = [
        (.maskSecondaryFn, KeyGlyph.globe.rawValue), (.maskControl, "⌃"), (.maskAlternate, "⌥"),
        (.maskShift, "⇧"), (.maskCommand, "⌘")
    ]
    private static let chordMask: CGEventFlags = [.maskControl, .maskAlternate, .maskShift, .maskCommand]
    private static let names: [Int: String] = [
        kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5",
        kVK_F6: "F6", kVK_F7: "F7", kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10",
        kVK_F11: "F11", kVK_F12: "F12", kVK_F13: "F13", kVK_F14: "F14", kVK_F15: "F15",
        kVK_F16: "F16", kVK_F17: "F17", kVK_F18: "F18", kVK_F19: "F19", kVK_F20: "F20",
        kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓",
        kVK_Escape: "⎋", kVK_Return: "↩", kVK_Tab: "⇥", kVK_Space: KeyGlyph.space.rawValue,
        kVK_Delete: "⌫", kVK_ForwardDelete: "⌦", kVK_Home: "↖", kVK_End: "↘",
        kVK_PageUp: "⇞", kVK_PageDown: "⇟", kVK_Help: KeyGlyph.help.rawValue, kVK_ANSI_KeypadEnter: "⌤",
        kVK_ANSI_KeypadClear: KeyGlyph.clear.rawValue, kVK_JIS_Kana: "かな", kVK_JIS_Eisu: "英数",
        kVK_ContextualMenu: KeyGlyph.contextMenu.rawValue,
        kVK_VolumeUp: KeyGlyph.volumeUp.rawValue, kVK_VolumeDown: KeyGlyph.volumeDown.rawValue,
        kVK_Mute: KeyGlyph.mute.rawValue,
        // These are virtual key codes delivered as keyDown, separate from NX auxiliary events.
        // See Apple's IOHIDKeyboard.cpp key map and pqrs::osx::cg_event::key_code.
        0x7F: KeyGlyph.power.rawValue, 0x81: KeyGlyph.spotlight.rawValue,
        0x82: KeyGlyph.dashboard.rawValue, 0x83: KeyGlyph.launchpad.rawValue,
        0x90: KeyGlyph.brightnessUp.rawValue, 0x91: KeyGlyph.brightnessDown.rawValue,
        0xA0: KeyGlyph.missionControl.rawValue, 0xA1: KeyGlyph.showDesktop.rawValue,
        0xB0: KeyGlyph.dictation.rawValue, 0xB2: KeyGlyph.doNotDisturb.rawValue
    ]

    private static let mediaKeys: [Int32: KeyGlyph] = [
        NX_KEYTYPE_SOUND_UP: .volumeUp, NX_KEYTYPE_SOUND_DOWN: .volumeDown, NX_KEYTYPE_MUTE: .mute,
        NX_KEYTYPE_BRIGHTNESS_UP: .brightnessUp, NX_KEYTYPE_BRIGHTNESS_DOWN: .brightnessDown,
        NX_KEYTYPE_PLAY: .playPause, NX_KEYTYPE_NEXT: .nextTrack, NX_KEYTYPE_PREVIOUS: .previousTrack,
        NX_KEYTYPE_FAST: .fastForward, NX_KEYTYPE_REWIND: .rewind, NX_KEYTYPE_EJECT: .eject,
        NX_KEYTYPE_ILLUMINATION_UP: .keyboardLightUp, NX_KEYTYPE_ILLUMINATION_DOWN: .keyboardLightDown,
        NX_KEYTYPE_ILLUMINATION_TOGGLE: .keyboardLightToggle,
        NX_POWER_KEY: .power, NX_KEYTYPE_HELP: .help, NX_KEYTYPE_MENU: .contextMenu,
        NX_KEYTYPE_NUM_LOCK: .clear // The extended Mac keypad reports its Clear key here.
    ]

    private var held: CGEventFlags = []
    private var pending: CGEventFlags = []
    private var fnHeld = false

    mutating func decode(_ type: CGEventType, _ event: CGEvent) -> (label: String, isRepeat: Bool)? {
        let code = Int(event.getIntegerValueField(.keyboardEventKeycode))
        var flags = event.flags.intersection(Self.chordMask)
        if type == .flagsChanged && code == kVK_Function {
            fnHeld = event.flags.contains(.maskSecondaryFn)
        }
        // macOS also sets the Fn bit on arrows and function keys when Fn was never pressed.
        if fnHeld && event.flags.contains(.maskSecondaryFn) { flags.insert(.maskSecondaryFn) }
        if type.rawValue == NSEvent.EventType.systemDefined.rawValue {
            guard let data = NSEvent(cgEvent: event),
                  data.subtype.rawValue == NX_SUBTYPE_AUX_CONTROL_BUTTONS else { return nil }
            // Auxiliary button events pack the key in the high word, state and repeat in the low word.
            let payload = data.data1
            guard (payload >> 8) & 0xff == NX_KEYDOWN,
                  let key = Self.mediaKeys[Int32((payload >> 16) & 0xffff)] else { return nil }
            pending = []
            held = flags
            return (Self.label(flags, key: key.rawValue), payload & 1 != 0)
        }
        defer { held = flags }

        if type == .flagsChanged {
            if code == kVK_CapsLock {
                pending = []
                return (Self.label(flags, key: "⇪"), false)
            }
            if !flags.subtracting(held).isEmpty {
                pending = flags
            } else if !held.subtracting(flags).isEmpty && !pending.isEmpty {
                defer { pending = [] }
                return (Self.label(pending), false)
            }
            return nil
        }
        guard type == .keyDown else { return nil }
        pending = []
        guard let name = Self.names[code] ?? PrintableKey.label(for: event, code: code) else { return nil }
        return (Self.label(flags, key: name), event.getIntegerValueField(.keyboardEventAutorepeat) != 0)
    }

    private static func label(_ flags: CGEventFlags, key: String? = nil) -> String {
        var parts = modifiers.compactMap { flags.contains($0.0) ? $0.1 : nil }
        if let key { parts.append(key) }
        return parts.joined(separator: " ")
    }
}
