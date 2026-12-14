import SwiftUI

/// NoteMark's look, matching the website: warm black panels with gold accents.
enum Theme {
    static let ink = Color(red: 0x1F / 255, green: 0x1C / 255, blue: 0x16 / 255)        // panel background
    static let inkRaised = Color(red: 0x2B / 255, green: 0x28 / 255, blue: 0x20 / 255)  // hover / fields
    static let paper = Color(red: 0xFB / 255, green: 0xF7 / 255, blue: 0xEA / 255)      // main text
    static let muted = Color(red: 0x9B / 255, green: 0x93 / 255, blue: 0x7F / 255)      // secondary text
    static let gold = Color(red: 0xF2 / 255, green: 0xB8 / 255, blue: 0x00 / 255)       // accent
    static let line = Color(red: 0x3A / 255, green: 0x35 / 255, blue: 0x2A / 255)       // borders

    static let mono = Font.system(size: 12, design: .monospaced)

    /// Rounded dark card used by every floating panel.
    struct Card: ViewModifier {
        var radius: CGFloat = 12
        func body(content: Content) -> some View {
            content
                .background(Theme.ink, in: RoundedRectangle(cornerRadius: radius))
                .overlay(RoundedRectangle(cornerRadius: radius).stroke(Theme.line))
                .environment(\.colorScheme, .dark)
        }
    }
}

extension View {
    func noteMarkCard(radius: CGFloat = 12) -> some View { modifier(Theme.Card(radius: radius)) }
}
