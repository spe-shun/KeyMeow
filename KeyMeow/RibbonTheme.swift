import Foundation

enum RibbonTheme: String, CaseIterable {
    case golden, siamese, blue, ragdoll, maine, calico
    case leopardCat, americanShorthair, bicolor, siberian
    case glass
    case appleLight = "classic" // Preserve the theme selected by earlier versions.
    case appleBlack

    static let initial: Self = .golden
    static let standardThemes = allCases.filter { !$0.isCat }
    static let catThemes = allCases.filter(\.isCat)

    var isCat: Bool {
        switch self {
        case .glass, .appleLight, .appleBlack: return false
        default: return true
        }
    }

    var title: String {
        switch self {
        case .golden: return String(localized: "Golden Shaded")
        case .siamese: return String(localized: "Siamese")
        case .blue: return String(localized: "British Blue")
        case .ragdoll: return String(localized: "Ragdoll")
        case .maine: return String(localized: "Maine Coon")
        case .calico: return String(localized: "Calico")
        case .leopardCat: return String(localized: "Leopard Cat")
        case .americanShorthair: return String(localized: "American Shorthair")
        case .bicolor: return String(localized: "Black & White")
        case .siberian: return String(localized: "Siberian Forest")
        case .glass: return String(localized: "Liquid Glass")
        case .appleLight: return String(localized: "Apple Light")
        case .appleBlack: return String(localized: "Apple Black")
        }
    }
}
