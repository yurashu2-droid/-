import SwiftUI
import UIKit

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: 1)
    }
}

/// The two inks every screen is drawn with. The same values are in Tools/make_art.py.
enum Ink {
    static let black = Color(hex: 0x0B0A10)
    static let bone = Color(hex: 0xF4F1FA)
}

/// One flat colour per story, on black or bone. Choosing a story recolours the whole app.
struct Palette: Equatable {
    var main: Color
    var deep: Color
    var onMain: Color
    /// Bone background instead of black.
    var isLight = false
    /// The status bar sits on `main`, so it needs dark text there.
    var darkStatus = false

    var ground: Color { isLight ? Ink.bone : Ink.black }
    var ink: Color { isLight ? Ink.black : Ink.bone }
    var faint: Color { Color(hex: isLight ? 0x6B6675 : 0x9A94A8) }

    static func of(_ id: ScenarioID) -> Palette {
        switch id {
        case .dark: return Palette(main: Color(hex: 0xD3122A), deep: Color(hex: 0x7E0718), onMain: Ink.bone)
        case .isekai: return Palette(main: Color(hex: 0x00A896), deep: Color(hex: 0x006F64), onMain: Ink.black, isLight: true, darkStatus: true)
        case .hero: return Palette(main: Color(hex: 0xFFC21A), deep: Color(hex: 0xE58A00), onMain: Ink.black, darkStatus: true)
        }
    }

    /// Violet belongs to oversleeping: it swallows any story once the last zone is gone.
    static let overslept = Palette(main: Color(hex: 0x6A1BE0), deep: Color(hex: 0x4B0FAE), onMain: Ink.bone)

    static func of(_ ending: Ending, in id: ScenarioID) -> Palette { ending.rank == 0 ? .overslept : .of(id) }
}

extension Font {
    static let minchoName = "ShipporiMinchoB1-ExtraBold"
    static let clockName = "GrenzeGotisch-ExtraBold"
    /// Fixed sizes: these are pictures as much as text, and the screens are laid out around them.
    static func mincho(_ size: CGFloat) -> Font { .custom(minchoName, fixedSize: size) }
    static func clock(_ size: CGFloat) -> Font { .custom(clockName, fixedSize: size) }
    static func gothic(_ size: CGFloat, _ weight: Font.Weight = .heavy) -> Font { .system(size: size, weight: weight) }
}

/// A phrase with its reading or plain meaning in small letters above, spread to the same width.
struct Ruby: View {
    let text: String
    let ruby: String
    var size: CGFloat
    var rubySize: CGFloat = 13
    var alignment: HorizontalAlignment = .center

    var body: some View {
        let wide = CGFloat(text.count) * size, small = CGFloat(ruby.count) * rubySize
        VStack(alignment: alignment, spacing: 0) {
            if small < wide * 0.95 {
                HStack(spacing: 0) {
                    ForEach(Array(ruby.enumerated()), id: \.offset) { _, c in Text(String(c)).frame(maxWidth: .infinity) }
                }
                .frame(minWidth: wide > 300 ? 0 : wide, idealWidth: wide, maxWidth: wide)  // a long title shrinks to fit a small phone
            } else {
                Text(ruby)
            }
            Text(text).font(.mincho(size)).lineLimit(1).minimumScaleFactor(0.6)
        }
        .font(.gothic(rubySize, .bold))
        .lineLimit(1)
        .accessibilityElement()
        .accessibilityLabel("\(ruby)、\(text)")
    }
}

/// Text with a thick outline behind it. SwiftUI cannot stroke text, so this draws the font's own shapes.
struct Outlined: View {
    let text: String
    var font = Font.minchoName
    var size: CGFloat
    var fill: Color
    var line: Color
    var width: CGFloat
    /// Shrinks the letters until they fit.
    var maxWidth: CGFloat = .infinity
    /// Crops the frame to the ink, so that numerals can be centred exactly.
    var tight = false

    var body: some View {
        let glyphs = Self.glyphs(text, font: font, size: size, maxWidth: maxWidth, tight: tight)
        ZStack(alignment: .topLeading) {
            glyphs.path.stroke(line, style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
            glyphs.path.fill(fill)
        }
        .frame(width: glyphs.size.width, height: glyphs.size.height)
        .accessibilityElement()
        .accessibilityLabel(text)
    }

    private static func glyphs(_ text: String, font name: String, size: CGFloat, maxWidth: CGFloat, tight: Bool) -> (path: Path, size: CGSize) {
        let font = UIFont(name: name, size: size) ?? .systemFont(ofSize: size, weight: .black)
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font]))
        let path = CGMutablePath()
        for run in (CTLineGetGlyphRuns(line) as? [CTRun]) ?? [] {
            let attributes = CTRunGetAttributes(run) as NSDictionary
            guard let value = attributes[kCTFontAttributeName as String] else { continue }
            let runFont = value as! CTFont   // Core Text always stores a CTFont here
            let count = CTRunGetGlyphCount(run)
            var glyphs = [CGGlyph](repeating: 0, count: count), positions = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(), &glyphs)
            CTRunGetPositions(run, CFRange(), &positions)
            for (glyph, at) in zip(glyphs, positions) {
                guard let shape = CTFontCreatePathForGlyph(runFont, glyph, nil) else { continue }
                path.addPath(shape, transform: CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: at.x, ty: font.ascender - at.y))
            }
        }
        let ink = path.boundingBoxOfPath
        var box = tight && !ink.isNull ? ink : CGRect(x: 0, y: 0, width: CTLineGetTypographicBounds(line, nil, nil, nil), height: font.lineHeight)
        let scale = min(1, maxWidth / max(1, box.width))
        let moved = Path(path).applying(CGAffineTransform(translationX: -box.minX, y: -box.minY).concatenating(.init(scaleX: scale, y: scale)))
        box.size = CGSize(width: box.width * scale, height: box.height * scale)
        return (moved, box.size)
    }
}

// MARK: shared pieces

/// Square, flat, and it gives when pressed.
struct Slab: ButtonStyle {
    var fill: Color
    var ink: Color
    var border: Color = .clear
    var height: CGFloat = 68

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(maxWidth: .infinity, minHeight: height)
            .foregroundStyle(ink)
            .background(fill)
            .overlay(Rectangle().strokeBorder(border, lineWidth: 2))
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.8 : 1)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

struct Tag: View {
    let text: String
    var fill: Color
    var ink: Color
    var size: CGFloat = 14
    var body: some View {
        Text(text).font(.gothic(size)).lineLimit(1).fixedSize()
            .padding(.horizontal, 9).padding(.vertical, 5)
            .foregroundStyle(ink).background(fill)
    }
}

/// Top row of the pushed screens.
struct TopBar<Trailing: View>: View {
    let title: String
    let ruby: String
    @ViewBuilder var trailing: Trailing
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        HStack(spacing: 6) {
            Button { dismiss() } label: {
                Image(systemName: "chevron.left").font(.system(size: 20, weight: .black)).frame(width: 44, height: 52, alignment: .leading)
            }
            .accessibilityLabel("戻る")
            Ruby(text: title, ruby: ruby, size: 28, alignment: .leading).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            trailing
        }
        .frame(minHeight: 56)
    }
}

extension View {
    /// Slow, endless turning. Stands still when Reduce Motion is on.
    func turning(every seconds: Double) -> some View { modifier(Turning(seconds: seconds)) }

    /// Calls back the moment a finger lands: a tap gesture would only answer when it lifts, too late for a rhythm.
    func onTouchDown(_ action: @escaping (CGPoint) -> Void) -> some View { modifier(TouchDown(action: action)) }
}

private struct Turning: ViewModifier {
    let seconds: Double
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var still

    func body(content: Content) -> some View {
        content
            .rotationEffect(.degrees(on ? 360 : 0))
            .animation(still ? nil : .linear(duration: seconds).repeatForever(autoreverses: false).paced, value: on)
            .onAppear { on = !still }
    }
}

private struct TouchDown: ViewModifier {
    let action: (CGPoint) -> Void
    @GestureState private var touch: CGPoint?

    func body(content: Content) -> some View {
        content
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).updating($touch) { value, state, _ in state = value.startLocation })
            .onChange(of: touch) { old, new in
                if old == nil, let new { action(new) }
            }
    }
}
