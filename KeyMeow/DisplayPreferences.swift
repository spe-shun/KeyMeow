import Foundation

struct DisplayPreferences: Equatable {
    static let limits = [2, 3, 4, 5]
    static let lifetimes = [1, 2, 3, 5]

    var theme: RibbonTheme
    var position: RibbonPosition
    var limit: Int
    var lifetime: Int
    var opacity: Int

    init(defaults: UserDefaults = .standard) {
        theme = defaults.string(forKey: "theme").flatMap(RibbonTheme.init(rawValue:)) ?? .initial
        position = defaults.string(forKey: "position").flatMap(RibbonPosition.init(rawValue:)) ?? .initial
        let count = defaults.integer(forKey: "limit")
        limit = Self.limits.contains(count) ? count : 4
        let duration = defaults.integer(forKey: "lifetime")
        lifetime = Self.lifetimes.contains(duration) ? duration : 3
        opacity = KeycapOpacity.stored(in: defaults)
    }

    func saveChanges(from previous: Self, in defaults: UserDefaults) {
        if theme != previous.theme { defaults.set(theme.rawValue, forKey: "theme") }
        if position != previous.position { defaults.set(position.rawValue, forKey: "position") }
        if limit != previous.limit { defaults.set(limit, forKey: "limit") }
        if lifetime != previous.lifetime { defaults.set(lifetime, forKey: "lifetime") }
        if opacity != previous.opacity { defaults.set(opacity, forKey: KeycapOpacity.key) }
    }
}
