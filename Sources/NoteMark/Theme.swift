import AppKit
import SwiftUI

/// NoteMark's look, matching the website. Dark mode: warm black with gold.
/// Light mode: white with gold. Gold selection with ink text in both.
enum Theme {
    private static func hex(_ v: UInt32) -> NSColor {
        NSColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
                blue: CGFloat(v & 0xFF) / 255, alpha: 1)
    }

    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? hex(dark) : hex(light)
        })
    }

    /// Panel background.
    static let ink = dynamic(light: 0xFFFFFF, dark: 0x1F1C16)
    /// Main text.
    static let paper = dynamic(light: 0x1F1C16, dark: 0xFBF7EA)
    /// Secondary text and icons.
    static let muted = dynamic(light: 0x8A8270, dark: 0x9B937F)
    /// Markdown hints (gold on dark, deeper gold on white so it stays readable).
    static let gold = dynamic(light: 0xC99400, dark: 0xF2B800)
    /// Selected row fill.
    static let selection = Color(nsColor: hex(0xF2B800))
    /// Text on the selected row.
    static let onSelection = Color(nsColor: hex(0x1F1C16))
    /// Borders and dividers.
    static let line = dynamic(light: 0xE6DEC4, dark: 0x3A352A)

    static let mono = Font.system(size: 12, design: .monospaced)

    /// Rounded card used by every floating panel.
    struct Card: ViewModifier {
        var radius: CGFloat = 12
        func body(content: Content) -> some View {
            content
                .background(Theme.ink, in: RoundedRectangle(cornerRadius: radius))
                .overlay(RoundedRectangle(cornerRadius: radius).stroke(Theme.line))
        }
    }
}

extension View {
    func noteMarkCard(radius: CGFloat = 12) -> some View { modifier(Theme.Card(radius: radius)) }
}

extension NSColor {
    convenience init?(hex: String) {
        let s = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        guard s.count == 6, let v = Int(s, radix: 16) else { return nil }
        self.init(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
                  blue: CGFloat(v & 0xFF) / 255, alpha: 1)
    }

    var hexString: String? {
        guard let c = usingColorSpace(.sRGB) else { return nil }
        let r = Int((c.redComponent * 255).rounded()), g = Int((c.greenComponent * 255).rounded()), b = Int((c.blueComponent * 255).rounded())
        return String(format: "#%02X%02X%02X", max(0, min(255, r)), max(0, min(255, g)), max(0, min(255, b)))
    }
}

extension HighlightColor {
    /// The Notes colour closest in hue to `color`, or nil when none is close (for example red).
    static func nearest(to color: NSColor) -> HighlightColor? {
        guard let c = color.usingColorSpace(.sRGB), c.saturationComponent > 0.08 else { return nil }
        func dist(_ a: CGFloat, _ b: CGFloat) -> CGFloat { let d = abs(a - b); return min(d, 1 - d) }
        let best = allCases.min { dist($0.swatch.usingColorSpace(.sRGB)!.hueComponent, c.hueComponent)
                                < dist($1.swatch.usingColorSpace(.sRGB)!.hueComponent, c.hueComponent) }!
        return dist(best.swatch.usingColorSpace(.sRGB)!.hueComponent, c.hueComponent) < 0.06 ? best : nil
    }
}
