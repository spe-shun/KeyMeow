import Foundation

/// Stable tokens keep the identity of a key independent of the app language and theme.
enum KeyGlyph: String {
    case space, globe, help, clear, power, contextMenu
    case launchpad, missionControl, showDesktop, spotlight, dashboard, dictation, doNotDisturb
    case brightnessUp, brightnessDown, keyboardLightUp, keyboardLightDown, keyboardLightToggle
    case volumeUp, volumeDown, mute, playPause, nextTrack, previousTrack, fastForward, rewind, eject

    static func forLabelToken(_ token: String) -> Self? { Self(rawValue: token) }

    var symbolName: String { legend.symbol }
    var fallback: String { self == .space ? "␣" : accessibilityLabel }
    var accessibilityLabel: String { NSLocalizedString(legend.name, comment: "Keyboard key") }

    private var legend: (symbol: String, name: String) {
        switch self {
        case .space: return ("space", "Space")
        case .globe: return ("globe", "Function")
        case .help: return ("questionmark.circle", "Help")
        case .clear: return ("clear", "Clear")
        case .power: return ("power", "Power")
        case .contextMenu: return ("list.bullet.rectangle", "Context Menu")
        case .launchpad: return ("square.grid.3x3.fill", "Launchpad")
        case .missionControl: return ("rectangle.3.group", "Mission Control")
        case .showDesktop: return ("desktopcomputer", "Show Desktop")
        case .spotlight: return ("magnifyingglass", "Spotlight")
        case .dashboard: return ("gauge", "Dashboard")
        case .dictation: return ("mic.fill", "Dictation")
        case .doNotDisturb: return ("moon.fill", "Do Not Disturb")
        case .brightnessUp: return ("sun.max", "Brightness +")
        case .brightnessDown: return ("sun.min", "Brightness −")
        case .keyboardLightUp: return ("light.max", "Keyboard Brightness +")
        case .keyboardLightDown: return ("light.min", "Keyboard Brightness −")
        case .keyboardLightToggle: return ("keyboard", "Keyboard Backlight")
        case .volumeUp: return ("speaker.wave.3.fill", "Volume +")
        case .volumeDown: return ("speaker.wave.1.fill", "Volume −")
        case .mute: return ("speaker.slash.fill", "Mute")
        case .playPause: return ("playpause.fill", "Play/Pause")
        case .nextTrack: return ("forward.end.fill", "Next Track")
        case .previousTrack: return ("backward.end.fill", "Previous Track")
        case .fastForward: return ("forward.fill", "Fast Forward")
        case .rewind: return ("backward.fill", "Rewind")
        case .eject: return ("eject.fill", "Eject")
        }
    }
}
