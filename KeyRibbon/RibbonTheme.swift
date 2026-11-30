import Foundation

enum RibbonTheme: String, CaseIterable {
    case glass, original, classic

    var title: String {
        switch self {
        case .glass: return "液态玻璃"
        case .original: return "原版双色"
        case .classic: return "经典 Mac"
        }
    }
}
