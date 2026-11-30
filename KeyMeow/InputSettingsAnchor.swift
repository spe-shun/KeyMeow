import AppKit
import CoreGraphics

enum InputSettingsAnchor {
    /// WindowServer supplies the bounds in points, measured down from the primary display's top edge.
    static func currentFrame(preferredSize: NSSize) -> NSRect? {
        guard let settings = NSWorkspace.shared.frontmostApplication,
              settings.bundleIdentifier == "com.apple.systempreferences",
              let primary = NSScreen.screens.first,
              let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
                as? [[String: Any]] else { return nil }

        let normalLevel = Int(CGWindowLevelForKey(.normalWindow))
        let frames: [CGRect] = windows.compactMap { window in
            guard window[kCGWindowOwnerPID as String] as? pid_t == settings.processIdentifier,
                  window[kCGWindowLayer as String] as? Int == normalLevel,
                  let bounds = window[kCGWindowBounds as String] as? NSDictionary,
                  let frame = CGRect(dictionaryRepresentation: bounds),
                  frame.width >= 400, frame.height >= 180 else { return nil }
            return CGRect(x: frame.minX, y: primary.frame.maxY - frame.maxY,
                          width: frame.width, height: frame.height)
        }
        // WindowServer lists front to back. Skip small auxiliary panels when a settings window is visible.
        guard let window = frames.first(where: { $0.width >= 580 && $0.height >= 340 }) ?? frames.first else {
            return nil
        }
        let content = detailPane(of: window)
        let screen = NSScreen.screens.max { lhs, rhs in
            let left = lhs.visibleFrame.intersection(content), right = rhs.visibleFrame.intersection(content)
            return left.width * left.height < right.width * right.height
        }
        guard let screen else { return nil }
        return frame(in: window, visibleScreen: screen.visibleFrame, preferredSize: preferredSize)
    }

    private static func detailPane(of window: NSRect) -> NSRect {
        // System Settings exposes window bounds but doesn't publish its split-view divider position.
        let sidebar = min(232, window.width * 0.32)
        return NSRect(x: window.minX + sidebar, y: window.minY,
                      width: window.width - sidebar, height: window.height)
    }

    static func frame(in window: NSRect, visibleScreen: NSRect, preferredSize: NSSize) -> NSRect? {
        let margin: CGFloat = 12
        let content = detailPane(of: window).intersection(visibleScreen)
        let width = floor(min(preferredSize.width, content.width - 2 * margin))
        // Keep both labels visible when the Settings window is partially offscreen.
        guard !content.isEmpty, width >= 300, preferredSize.height > 0 else { return nil }
        let height = ceil(preferredSize.height)
        var origin = NSPoint(x: (content.midX - width / 2).rounded(), y: ceil(content.minY + margin))
        // Preserve the upper portion for the list and its + button, even on a short or clipped window.
        if origin.y + height > window.maxY - 220 {
            let below = floor(window.minY - margin - height)
            if below >= visibleScreen.minY {
                origin.y = below
            } else if window.maxX + margin + width <= visibleScreen.maxX {
                origin.x = window.maxX + margin
            } else if window.minX - margin - width >= visibleScreen.minX {
                origin.x = window.minX - margin - width
            } else {
                return nil
            }
        }
        let result = NSRect(origin: origin, size: NSSize(width: width, height: height))
        return visibleScreen.contains(result) ? result : nil
    }
}
