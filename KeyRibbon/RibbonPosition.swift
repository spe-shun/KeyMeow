import AppKit

enum RibbonPosition: String, CaseIterable {
    case topLeft, topCenter, topRight, bottomLeft, bottomCenter, bottomRight

    var title: String {
        switch self {
        case .topLeft: return "左上"
        case .topCenter: return "上方居中"
        case .topRight: return "右上"
        case .bottomLeft: return "左下"
        case .bottomCenter: return "下方居中"
        case .bottomRight: return "右下"
        }
    }

    private var alignment: CGFloat {
        switch self {
        case .topLeft, .bottomLeft: return 0
        case .topCenter, .bottomCenter: return 0.5
        case .topRight, .bottomRight: return 1
        }
    }

    func panelFrame(in available: NSRect) -> NSRect {
        let width = min(960, available.width)
        let height: CGFloat = 76
        let x = available.minX + (available.width - width) * alignment
        let y: CGFloat
        switch self {
        case .topLeft, .topCenter, .topRight: y = available.maxY - height - 25
        case .bottomLeft, .bottomCenter, .bottomRight: y = available.minY + 25
        }
        return NSRect(x: x.rounded(), y: y.rounded(), width: width, height: height)
    }

    func rightEdge(of rowWidth: CGFloat, in panelWidth: CGFloat, lifetime: TimeInterval) -> CGFloat {
        // Leave enough room to drift left before the oldest cap disappears.
        switch self {
        case .topLeft, .bottomLeft: return max(31, 8 * lifetime + 18) + rowWidth
        case .topCenter, .bottomCenter: return (panelWidth + rowWidth) / 2
        case .topRight, .bottomRight: return panelWidth - 31
        }
    }
}
