import Foundation

enum RibbonTheme: String, CaseIterable {
    case glass, original, classic

    var title: String {
        switch self {
        case .glass: return "暖瓷玻璃"
        case .original: return "暖瓷双色"
        case .classic: return "经典 Mac"
        }
    }
}
