import SwiftUI

/// Bloom's palette: warm creams with deep forest greens.
enum Theme {
    static let cream       = Color(hex: 0xF4EDE0)   // page background
    static let creamLight  = Color(hex: 0xFBF7EF)   // cards
    static let creamDeep   = Color(hex: 0xE8DDC9)   // dividers, chips
    static let forest      = Color(hex: 0x1F3D2B)   // primary
    static let forestDark  = Color(hex: 0x14281C)   // headings
    static let moss        = Color(hex: 0x4F7A5A)   // secondary accents
    static let sage        = Color(hex: 0xA9BFA8)   // soft fills
    static let bark        = Color(hex: 0x6B5B4B)   // secondary text
    static let honey       = Color(hex: 0xC8964A)   // rating stars

    static func title(_ size: CGFloat = 28) -> Font {
        .system(size: size, weight: .semibold, design: .serif)
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

// MARK: - Reusable styling

struct CardModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(16)
            .background(Theme.creamLight, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Theme.creamDeep, lineWidth: 1)
            )
    }
}

extension View {
    func card() -> some View { modifier(CardModifier()) }

    /// Cream page background + forest-tinted nav bar, used on every screen.
    func bloomScreen() -> some View {
        self
            .scrollContentBackground(.hidden)
            .background(Theme.cream.ignoresSafeArea())
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Theme.creamLight)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(Theme.forest.opacity(configuration.isPressed ? 0.8 : 1),
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

/// A small rounded tag, used for flavor notes.
struct Chip: View {
    let text: String
    var selected = false

    var body: some View {
        Text(text)
            .font(.subheadline)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .foregroundStyle(selected ? Theme.creamLight : Theme.forest)
            .background(selected ? Theme.forest : Theme.creamDeep.opacity(0.7), in: Capsule())
    }
}

struct SectionHeader: View {
    let title: String
    var body: some View {
        Text(title.uppercased())
            .font(.caption.weight(.semibold))
            .tracking(1.2)
            .foregroundStyle(Theme.bark)
    }
}

struct EmptyStateView: View {
    let symbol: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 44, weight: .light))
                .foregroundStyle(Theme.moss)
            Text(title)
                .font(Theme.title(22))
                .foregroundStyle(Theme.forestDark)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(Theme.bark)
                .multilineTextAlignment(.center)
        }
        .padding(32)
        .frame(maxWidth: .infinity)
    }
}
