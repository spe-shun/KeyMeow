import Foundation

enum RibbonTheme: String, CaseIterable {
    case original, glass, classic

    var title: String {
        switch self {
        case .glass: return String(localized: "Liquid Glass")
        case .original: return String(localized: "Porcelain Yellow")
        case .classic: return String(localized: "Classic Mac")
        }
    }
}
