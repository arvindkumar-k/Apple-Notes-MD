import AppKit
import SwiftUI

/// A borderless panel that floats over Notes without taking focus from it.
final class FloatingPanel: NSPanel {
    var allowsKey = false

    init(rect: NSRect = .zero, allowsKey: Bool = false) {
        self.allowsKey = allowsKey
        super.init(contentRect: rect, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        isFloatingPanel = true
        level = .popUpMenu
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        becomesKeyOnlyIfNeeded = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
    }

    override var canBecomeKey: Bool { allowsKey }
    override var canBecomeMain: Bool { false }
}

/// Lets the first click land on a button even though NoteMark isn't active.
final class ClickThroughHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

extension NSScreen {
    static func containing(_ p: NSPoint) -> NSScreen? {
        screens.first { $0.frame.contains(p) } ?? main
    }
}

extension NSRect {
    /// Keeps a rectangle inside the visible part of the screen that holds `anchor`.
    func clamped(near anchor: NSPoint) -> NSRect {
        guard let vis = NSScreen.containing(anchor)?.visibleFrame else { return self }
        var r = self
        r.origin.x = min(max(r.origin.x, vis.minX + 4), vis.maxX - r.width - 4)
        r.origin.y = min(max(r.origin.y, vis.minY + 4), vis.maxY - r.height - 4)
        return r
    }
}
