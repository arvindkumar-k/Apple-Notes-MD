import AppKit
import ApplicationServices

/// Thin helpers over the Accessibility C API.
enum AX {
    static func copy(_ el: AXUIElement, _ name: String) -> CFTypeRef? {
        var v: CFTypeRef?
        guard AXUIElementCopyAttributeValue(el, name as CFString, &v) == .success else { return nil }
        return v
    }

    static func element(_ el: AXUIElement, _ name: String) -> AXUIElement? {
        guard let v = copy(el, name), CFGetTypeID(v) == AXUIElementGetTypeID() else { return nil }
        return (v as! AXUIElement)
    }

    static func string(_ el: AXUIElement, _ name: String) -> String? {
        copy(el, name) as? String
    }

    static func number(_ el: AXUIElement, _ name: String) -> Int? {
        (copy(el, name) as? NSNumber)?.intValue
    }

    static func bool(_ el: AXUIElement, _ name: String) -> Bool? {
        (copy(el, name) as? NSNumber)?.boolValue
    }

    static func children(_ el: AXUIElement) -> [AXUIElement] {
        guard let v = copy(el, kAXChildrenAttribute as String) as? [AnyObject] else { return [] }
        return v.compactMap { obj in
            CFGetTypeID(obj) == AXUIElementGetTypeID() ? (obj as! AXUIElement) : nil
        }
    }

    static func role(_ el: AXUIElement) -> String? {
        string(el, kAXRoleAttribute as String)
    }

    static func range(_ el: AXUIElement, _ name: String) -> NSRange? {
        guard let v = copy(el, name), CFGetTypeID(v) == AXValueGetTypeID() else { return nil }
        var r = CFRange()
        guard AXValueGetValue(v as! AXValue, .cfRange, &r) else { return nil }
        return NSRange(location: r.location, length: r.length)
    }

    static func axRange(_ r: NSRange) -> AXValue? {
        var cf = CFRange(location: r.location, length: r.length)
        return AXValueCreate(.cfRange, &cf)
    }

    @discardableResult
    static func set(_ el: AXUIElement, _ name: String, _ value: CFTypeRef) -> Bool {
        AXUIElementSetAttributeValue(el, name as CFString, value) == .success
    }

    static func parameterized(_ el: AXUIElement, _ name: String, _ param: CFTypeRef) -> CFTypeRef? {
        var v: CFTypeRef?
        guard AXUIElementCopyParameterizedAttributeValue(el, name as CFString, param, &v) == .success else { return nil }
        return v
    }

    /// Screen rectangle (Cocoa coordinates, origin bottom-left) for a text range.
    static func bounds(_ el: AXUIElement, for r: NSRange) -> NSRect? {
        guard let param = axRange(r),
              let v = parameterized(el, kAXBoundsForRangeParameterizedAttribute as String, param),
              CFGetTypeID(v) == AXValueGetTypeID() else { return nil }
        var rect = CGRect.zero
        guard AXValueGetValue(v as! AXValue, .cgRect, &rect), rect.width >= 0 else { return nil }
        // AX uses a top-left origin on the primary screen.
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
        return NSRect(x: rect.minX, y: primaryHeight - rect.maxY, width: rect.width, height: rect.height)
    }

    @discardableResult
    static func press(_ el: AXUIElement) -> Bool {
        AXUIElementPerformAction(el, kAXPressAction as CFString) == .success
    }

    static var isTrusted: Bool { AXIsProcessTrusted() }

    static func requestTrust() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }
}
