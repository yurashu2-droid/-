import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: 1)
    }
}

/// App-wide tokens from the design canvas: night ink, champagne gold, Mincho headings.
enum Theme {
    static let night = Color(hex: 0x0B0E1A)
    static let surface = Color(hex: 0x131A2C)
    static let line = Color(hex: 0x222A42)
    static let line2 = Color(hex: 0x2A3350)
    static let ink = Color(hex: 0xEEEAE0)
    static let muted = Color(hex: 0xA3A9BD)
    static let faint = Color(hex: 0x6E7591)
    static let gold = Color(hex: 0xE3BE74)
    static let onGold = Color(hex: 0x14110A)

    /// Hiragino Mincho ships with iOS, so no font files are bundled.
    static func mincho(_ size: CGFloat, bold: Bool = true, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom(bold ? "HiraMinProN-W6" : "HiraMinProN-W3", size: size, relativeTo: style)
    }

    static func numerals(_ size: CGFloat) -> Font { .system(size: size, weight: .light, design: .serif) }

    static func latin(_ size: CGFloat = 12) -> Font { .system(size: size, weight: .medium, design: .serif) }

    static func body(_ size: CGFloat = 15, weight: Font.Weight = .regular) -> Font { .system(size: size, weight: weight) }
}

/// Each scenario has its own palette, used on its card, ring screen and ending card.
struct ScenarioTheme {
    var ground: Color      // ring screen background
    var card: Color
    var cardLine: Color
    var ink: Color
    var sub: Color
    var accent: Color      // text-safe accent
    var deep: Color        // line art
    var dim: Color
    var darker: Color
    var onAccent: Color
    var isLight: Bool

    static func of(_ id: ScenarioID) -> ScenarioTheme {
        switch id {
        case .dark:
            return ScenarioTheme(ground: Color(hex: 0x0A0508), card: Color(hex: 0x1C0B12), cardLine: Color(hex: 0x4A1A27),
                                 ink: Color(hex: 0xF1E8EA), sub: Color(hex: 0xC9B4BA), accent: Color(hex: 0xE8677A),
                                 deep: Color(hex: 0xC8394F), dim: Color(hex: 0x5A1A2A), darker: Color(hex: 0x3A1520),
                                 onAccent: Color(hex: 0x1C0B12), isLight: false)
        case .isekai:
            return ScenarioTheme(ground: Color(hex: 0xF2EEE4), card: Color(hex: 0xF2EEE4), cardLine: Color(hex: 0xDDD6C6),
                                 ink: Color(hex: 0x26283A), sub: Color(hex: 0x55576A), accent: Color(hex: 0x4A5DA3),
                                 deep: Color(hex: 0x5B6FB5), dim: Color(hex: 0xC9C2B0), darker: Color(hex: 0xDDD6C6),
                                 onAccent: Color(hex: 0xF2EEE4), isLight: true)
        case .hero:
            return ScenarioTheme(ground: Color(hex: 0x120E0A), card: Color(hex: 0x1B1510), cardLine: Color(hex: 0x3A2C1E),
                                 ink: Color(hex: 0xF1E9DD), sub: Color(hex: 0xC4B5A2), accent: Color(hex: 0xE58A45),
                                 deep: Color(hex: 0xC9A063), dim: Color(hex: 0x6B5236), darker: Color(hex: 0x3A2C1E),
                                 onAccent: Color(hex: 0x1B1510), isLight: false)
        }
    }
}

// MARK: shared pieces

struct BackButton: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        Button { dismiss() } label: {
            Image(systemName: "chevron.left").font(.system(size: 19, weight: .regular)).frame(width: 44, height: 44)
        }
        .accessibilityLabel("戻る")
        .padding(.leading, -10)
    }
}

struct SectionLabel: View {
    let text: String
    var body: some View {
        Text(text).font(.system(size: 13)).tracking(1.5).foregroundStyle(Theme.muted)
    }
}

struct GoldButtonStyle: ButtonStyle {
    var filled = true
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: filled ? .bold : .medium))
            .frame(maxWidth: .infinity, minHeight: 56)
            .foregroundStyle(filled ? Theme.onGold : Theme.gold)
            .background(Capsule().fill(filled ? Theme.gold : .clear))
            .overlay(Capsule().stroke(Theme.gold, lineWidth: filled ? 0 : 1))
            .opacity(configuration.isPressed ? 0.75 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}

/// The small four-pip progress used on cards: one pip per ending, lit when found.
struct EndingPips: View {
    let scenario: Scenario
    let collection: EndingCollection
    var width: CGFloat = 28
    var body: some View {
        let theme = ScenarioTheme.of(scenario.id)
        HStack(spacing: 6) {
            ForEach(scenario.endings.sorted { $0.rank > $1.rank }) { e in
                Capsule().fill(collection.has(e.id) ? theme.accent : theme.cardLine).frame(width: width, height: 4)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("結末 \(collection.found(in: scenario)) / \(scenario.endings.count)")
    }
}
