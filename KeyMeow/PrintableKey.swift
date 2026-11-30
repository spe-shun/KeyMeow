import AppKit
import Carbon.HIToolbox

enum PrintableKey {
    // Physical key legends are used only when neither the event nor the layout supplies a character.
    private static let keycaps: [Int: String] = [
        kVK_ANSI_A: "A", kVK_ANSI_B: "B", kVK_ANSI_C: "C", kVK_ANSI_D: "D", kVK_ANSI_E: "E",
        kVK_ANSI_F: "F", kVK_ANSI_G: "G", kVK_ANSI_H: "H", kVK_ANSI_I: "I", kVK_ANSI_J: "J",
        kVK_ANSI_K: "K", kVK_ANSI_L: "L", kVK_ANSI_M: "M", kVK_ANSI_N: "N", kVK_ANSI_O: "O",
        kVK_ANSI_P: "P", kVK_ANSI_Q: "Q", kVK_ANSI_R: "R", kVK_ANSI_S: "S", kVK_ANSI_T: "T",
        kVK_ANSI_U: "U", kVK_ANSI_V: "V", kVK_ANSI_W: "W", kVK_ANSI_X: "X", kVK_ANSI_Y: "Y", kVK_ANSI_Z: "Z",
        kVK_ANSI_0: "0", kVK_ANSI_1: "1", kVK_ANSI_2: "2", kVK_ANSI_3: "3", kVK_ANSI_4: "4",
        kVK_ANSI_5: "5", kVK_ANSI_6: "6", kVK_ANSI_7: "7", kVK_ANSI_8: "8", kVK_ANSI_9: "9",
        kVK_ANSI_Minus: "-", kVK_ANSI_Equal: "=", kVK_ANSI_Grave: "`", kVK_ANSI_Quote: "'",
        kVK_ANSI_LeftBracket: "[", kVK_ANSI_RightBracket: "]", kVK_ANSI_Backslash: "\\",
        kVK_ANSI_Semicolon: ";", kVK_ANSI_Comma: ",", kVK_ANSI_Period: ".", kVK_ANSI_Slash: "/",
        kVK_ANSI_Keypad0: "0", kVK_ANSI_Keypad1: "1", kVK_ANSI_Keypad2: "2", kVK_ANSI_Keypad3: "3",
        kVK_ANSI_Keypad4: "4", kVK_ANSI_Keypad5: "5", kVK_ANSI_Keypad6: "6", kVK_ANSI_Keypad7: "7",
        kVK_ANSI_Keypad8: "8", kVK_ANSI_Keypad9: "9", kVK_ANSI_KeypadDecimal: ".", kVK_ANSI_KeypadMultiply: "*",
        kVK_ANSI_KeypadPlus: "+", kVK_ANSI_KeypadDivide: "/", kVK_ANSI_KeypadMinus: "-", kVK_ANSI_KeypadEquals: "=",
        kVK_ISO_Section: "§", kVK_JIS_Yen: "¥", kVK_JIS_Underscore: "_", kVK_JIS_KeypadComma: ","
    ]

    static func label(for event: CGEvent, code: Int) -> String? {
        if let key = printable(NSEvent(cgEvent: event)?.characters(byApplyingModifiers: [])) { return key }
        guard let fallback = keycaps[code] else { return nil }
        let keyboardType = UInt32(truncatingIfNeeded: event.getIntegerValueField(.keyboardEventKeyboardType))
        return layoutLegend(code: UInt16(code), keyboardType: keyboardType) ?? fallback
    }

    private static func printable(_ text: String?) -> String? {
        guard let text, text.count == 1, text.rangeOfCharacter(from: .controlCharacters) == nil,
              text.unicodeScalars.allSatisfy({ $0.properties.generalCategory != .privateUse && $0.value != 0xFFFD })
        else { return nil }
        return text.uppercased()
    }

    // A dead key can deliver no text. Ask for its keycap in the active keyboard layout without composing it.
    private static func layoutLegend(code: UInt16, keyboardType: UInt32) -> String? {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let property = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData)
        else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(property).takeUnretainedValue()
        return withExtendedLifetime(source) {
            guard let bytes = CFDataGetBytePtr(data) else { return nil }
            let layout = UnsafeRawPointer(bytes).assumingMemoryBound(to: UCKeyboardLayout.self)
            var state: UInt32 = 0
            var length = 0
            var buffer = [UniChar](repeating: 0, count: 8)
            let result = UCKeyTranslate(layout, code, UInt16(kUCKeyActionDisplay), 0,
                                        keyboardType == 0 ? UInt32(LMGetKbdType()) : keyboardType,
                                        OptionBits(kUCKeyTranslateNoDeadKeysMask), &state, buffer.count, &length, &buffer)
            guard result == noErr, length > 0 else { return nil }
            return printable(String(decoding: buffer.prefix(length), as: UTF16.self))
        }
    }
}
