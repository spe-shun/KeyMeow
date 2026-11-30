import Foundation

enum KeycapOpacity {
    static let key = "opacity"
    static let initial = 85
    static let range = 10...100
    static let stops = [10, 25, 50, 70, 85, 100]

    static func stored(in defaults: UserDefaults) -> Int {
        let value = defaults.integer(forKey: key)
        return range.contains(value) ? value : initial
    }

    static func snapped(_ raw: Double) -> Int {
        let bounded = min(Double(range.upperBound), max(Double(range.lowerBound), raw))
        return stops.first { abs(Double($0) - bounded) <= 2 } ?? Int(bounded.rounded())
    }

    static func fraction(_ percent: Int) -> CGFloat { CGFloat(percent) / 100 }
}
