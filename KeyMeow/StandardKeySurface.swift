import AppKit
import QuartzCore

/// The key's edge and surface share opacity. Its legend is drawn separately so it stays legible.
final class StandardKeySurface: NSView {
    private let theme: RibbonTheme
    private let material: NSView?
    private lazy var wall = CALayer()
    private lazy var finishView = NSView()
    private lazy var finish = CAGradientLayer()
    private lazy var edge = CAGradientLayer()
    private lazy var edgeMask = CAShapeLayer()

    var radius: CGFloat {
        switch theme {
        case .appleLight: return 6
        case .glass: return 15
        default: return 9
        }
    }

    init(theme: RibbonTheme) {
        self.theme = theme
        if theme == .glass {
            if #available(macOS 26, *) {
                let glass = NSGlassEffectView()
                glass.style = .clear
                glass.cornerRadius = 15
                material = glass
            } else {
                let blur = NSVisualEffectView()
                blur.material = .popover
                blur.blendingMode = .behindWindow
                blur.state = .active
                blur.wantsLayer = true
                blur.layer?.cornerRadius = 15
                blur.layer?.masksToBounds = true
                material = blur
            }
        } else {
            material = nil
        }
        super.init(frame: .zero)
        wantsLayer = true
        setAccessibilityElement(false)
        if theme == .appleLight {
            layer?.cornerRadius = radius
            layer?.cornerCurve = .continuous
            updateColors()
            return
        }
        wall.cornerRadius = radius
        wall.cornerCurve = .continuous
        layer?.addSublayer(wall)
        if let material { addSubview(material) }

        // Keep the finish above AppKit's native material without changing the material's own layer.
        finishView.layer = finish
        finishView.wantsLayer = true
        finishView.setAccessibilityElement(false)
        addSubview(finishView)
        finish.cornerRadius = radius
        finish.cornerCurve = .continuous
        finish.masksToBounds = true
        finish.startPoint = CGPoint(x: 0.45, y: 1)
        finish.endPoint = CGPoint(x: 0.55, y: 0)
        edge.startPoint = CGPoint(x: 0.18, y: 1)
        edge.endPoint = CGPoint(x: 0.82, y: 0)
        edgeMask.fillColor = nil
        edgeMask.strokeColor = NSColor.white.cgColor
        edgeMask.lineWidth = theme == .glass ? 1.2 : 1
        edge.mask = edgeMask
        finish.addSublayer(edge)
        updateColors()
    }

    required init?(coder: NSCoder) { nil }

    override func layout() {
        super.layout()
        guard theme != .appleLight else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        let lip: CGFloat = theme == .glass ? 0 : 2.5
        let outer = bounds.insetBy(dx: 1, dy: 1)
        let top = NSRect(x: outer.minX, y: outer.minY + lip, width: outer.width,
                         height: max(0, outer.height - lip))
        wall.frame = outer
        material?.frame = top
        finishView.frame = top
        edge.frame = finish.bounds
        edgeMask.frame = edge.bounds
        edgeMask.path = CGPath(roundedRect: edge.bounds.insetBy(dx: 0.6, dy: 0.6),
                               cornerWidth: radius, cornerHeight: radius, transform: nil)
        wall.shadowPath = CGPath(roundedRect: wall.bounds, cornerWidth: radius,
                                 cornerHeight: radius, transform: nil)
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateColors()
    }

    private func updateColors() {
        let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        func gray(_ white: CGFloat, _ alpha: CGFloat = 1) -> CGColor {
            NSColor(srgbRed: white, green: white, blue: white, alpha: alpha).cgColor
        }
        if theme == .appleLight {
            layer?.backgroundColor = gray(dark ? 0.24 : 239.0 / 255)
            return
        }
        wall.shadowColor = gray(0)
        wall.shadowOffset = CGSize(width: 0, height: -1)
        wall.shadowRadius = 1.5
        if theme == .glass {
            // A clear center leaves refraction to AppKit. The curved edge catches opposing light.
            wall.backgroundColor = nil
            wall.shadowOpacity = 0.14
            finish.colors = [gray(1, dark ? 0.11 : 0.13), gray(1, 0.01), gray(0, 0.035)]
            edge.colors = [gray(1, 0.85), gray(1, 0.28), gray(0, dark ? 0.32 : 0.22)]
        } else {
            wall.backgroundColor = gray(0.073)
            wall.shadowOpacity = 0.23
            finish.colors = [gray(0.235), gray(0.192), gray(0.15)]
            edge.colors = [gray(1, 0.30), gray(1, 0.09), gray(0, 0.28)]
        }
    }
}
