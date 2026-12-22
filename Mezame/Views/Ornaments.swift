import SwiftUI

/// Wedges of light from the middle, out past the corners.
struct Rays: Shape {
    var count = 24
    var width = 0.1

    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY), r = hypot(rect.width, rect.height)
        var p = Path()
        for i in 0..<count {
            let a = Double(i) / Double(count) * 2 * .pi
            p.move(to: c)
            p.addLine(to: CGPoint(x: c.x + r * cos(a), y: c.y + r * sin(a)))
            p.addLine(to: CGPoint(x: c.x + r * cos(a + width), y: c.y + r * sin(a + width)))
            p.closeSubpath()
        }
        return p
    }
}

/// The torn edge between a picture and the panel below it.
struct TornEdge: Shape {
    func path(in rect: CGRect) -> Path {
        let ys = [(0.0, 0.7), (0.154, 0.1), (0.246, 0.9), (0.385, 0.0), (0.549, 1.0), (0.692, 0.1), (0.846, 0.9), (1.0, 0.2)]
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        for (x, y) in ys { p.addLine(to: CGPoint(x: rect.minX + x * rect.width, y: rect.minY + y * rect.height)) }
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

/// Hides the drawing behind the clock and battery at the top of the screen.
struct StatusFade: View {
    let height: CGFloat
    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: height * 0.8)
            LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: height * 0.5)
            Color.black
        }
    }
}

/// The story's magic circle, turning slowly.
struct MagicCircle: View {
    let story: ScenarioID
    var size: CGFloat = 512
    var body: some View {
        Image("circle_\(story.rawValue)").resizable().frame(width: size, height: size)
            .turning(every: 240)
            .id(story)
            .accessibilityHidden(true)
    }
}

/// The big picture of an ending: one kanji and what happened to it. `front` slams in over the background.
struct EndingArt: View {
    let id: String
    var revealed = true
    /// Height left for it on screen. Where that is short, the kanji shrinks so its head stays in view.
    var room: CGFloat = .infinity
    var body: some View {
        ZStack {
            Image("end_\(id)_back").resizable()
            GeometryReader { geo in
                Image("end_\(id)").resizable()
                    .scaleEffect(revealed ? 1 : 2.2)
                    .opacity(revealed ? 1 : 0)
                    .scaleEffect(min(1, room / (geo.size.height * 0.86)), anchor: .bottom)
            }
        }
        .aspectRatio(390.0 / 520, contentMode: .fill)
        .accessibilityHidden(true)
    }
}

/// The ring screen's picture, laid out in a 390×480 design space (scaled by the caller).
/// It reads the mini-game so that fist, heartbeat and cracks move with the beat you have to hit.
struct RingArt: View {
    static let size = CGSize(width: 390, height: 480)
    let story: ScenarioID
    let palette: Palette
    @ObservedObject var game: MiniGame
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        ZStack {
            switch story {
            case .dark: dark
            case .isekai: isekai
            case .hero: hero
            }
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .accessibilityHidden(true)
    }

    /// 0 at rest, 1 on the beat: rushes in just before it and falls back right after.
    private var swing: Double {
        let p = game.phase
        return p > 0.5 ? pow((p - 0.5) / 0.5, 2.4) : max(0, 1 - p / 0.2)
    }

    private var disc: some View {
        ZStack {
            Circle().fill(palette.main)
            Rays(count: 26, width: 0.09).fill(palette.deep).drawingGroup().turning(every: 160).clipShape(Circle())
        }
    }

    @ViewBuilder private var dark: some View {
        ZStack {
            disc
            Circle().fill(palette.main).frame(width: 224, height: 224)
        }
        .frame(width: 344, height: 344).position(x: 196, y: 318)
        Image("ring_dark").resizable()
        Image("ring_dark_fist").resizable().frame(width: 200, height: 240)
            .rotationEffect(.degrees(8 - 10 * swing))
            .scaleEffect(still ? 0.95 : 0.86 + 0.42 * swing)
            .position(x: 297 - (still ? 0 : 34 * swing), y: 404 - (still ? 0 : 20 * swing))
        Circle().stroke(Ink.bone, lineWidth: 5)
            .frame(width: 150 + 150 * (1 - game.phase), height: 150 + 150 * (1 - game.phase))
            .opacity(game.phase)
            .position(x: 284, y: 392)
    }

    @ViewBuilder private var isekai: some View {
        disc.frame(width: 352, height: 352).position(x: 195, y: 326)
        if palette.isLight {
            Circle().fill(palette.main).frame(width: 352, height: 352).position(x: 195, y: 326)
            MagicCircle(story: .isekai, size: 358).position(x: 195, y: 326)
        }
        Image("ring_isekai").resizable()
        pulse.stroke(palette.ground, style: StrokeStyle(lineWidth: 15, lineJoin: .round))
        pulse.stroke(palette.ink, style: StrokeStyle(lineWidth: 6, lineJoin: .round))
        Image(systemName: "heart.fill").font(.system(size: 34)).foregroundStyle(palette.main)
            .background(Image(systemName: "heart.fill").font(.system(size: 46)).foregroundStyle(palette.ink))
            .scaleEffect(1 + 0.35 * swing)
            .position(x: 195, y: 432)
    }

    /// Heartbeats travelling from the right; one crosses the heart in the middle on every beat.
    private var pulse: Path {
        var p = Path()
        p.move(to: CGPoint(x: -20, y: 432))
        for i in -1...2 {
            let x = 195 + (Double(i) - game.phase) * 230
            for (dx, y) in [(-46.0, 432.0), (-34, 404), (-18, 466), (-2, 392), (14, 462), (28, 418), (38, 432)] {
                p.addLine(to: CGPoint(x: x + dx, y: y))
            }
        }
        p.addLine(to: CGPoint(x: 410, y: 432))
        return p
    }

    @ViewBuilder private var hero: some View {
        Circle().fill(Ink.bone).frame(width: 236, height: 236).position(x: 195, y: 318)
        Image("ring_hero").resizable()
        Self.cracks.trim(from: 0, to: 0.15 + 0.85 * game.progress)
            .stroke(palette.main, style: StrokeStyle(lineWidth: 5 + 4 * game.progress, lineCap: .round, lineJoin: .round))
        if !game.done {
            ZStack {
                Circle().fill(palette.main.opacity(0.35)).frame(width: 88, height: 88).scaleEffect(1 + 0.12 * sin(game.phase * 2 * .pi))
                Circle().stroke(Ink.black, lineWidth: 9).frame(width: 50, height: 50)
                Circle().stroke(palette.main, lineWidth: 5).frame(width: 50, height: 50)
                Circle().fill(Ink.bone).frame(width: 20, height: 20)
            }
            .position(x: game.target.x * Self.size.width, y: game.target.y * Self.size.height)
        }
    }

    private static let cracks: Path = {
        var p = Path()
        for line in [[(196, 390), (186, 412), (204, 428), (190, 462)], [(186, 412), (158, 426), (150, 454)], [(204, 428), (240, 432), (256, 458)],
                     [(158, 426), (118, 422), (96, 440)], [(240, 432), (276, 424), (304, 440)]] {
            p.addLines(line.map { CGPoint(x: $0.0, y: $0.1) })
        }
        return p
    }()
}
