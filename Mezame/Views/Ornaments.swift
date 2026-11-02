import SwiftUI

/// Line-art emblems for each scenario, drawn in a 180×180 design space and scaled to fit.
struct ScenarioEmblem: View {
    let id: ScenarioID
    var color: Color

    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width, size.height) / 180
            ctx.translateBy(x: (size.width - 180 * s) / 2, y: (size.height - 180 * s) / 2)
            ctx.scaleBy(x: s, y: s)
            let c = CGPoint(x: 90, y: 90)
            switch id {
            case .dark:
                ctx.stroke(Path.circle(c, 78), with: .color(color), lineWidth: 0.8)
                ctx.stroke(Path.circle(c, 60), with: .color(color), style: StrokeStyle(lineWidth: 0.6, dash: [2, 5]))
                ctx.stroke(Path.poly([(90, 14), (156, 128), (24, 128)]), with: .color(color), lineWidth: 0.6)
                ctx.stroke(Path.poly([(90, 166), (24, 52), (156, 52)]), with: .color(color), lineWidth: 0.6)
            case .isekai:
                ctx.stroke(Path.circle(c, 30), with: .color(color), lineWidth: 0.8)
                ctx.stroke(Path.circle(c, 54), with: .color(color), lineWidth: 0.6)
                ctx.stroke(Path.circle(c, 78), with: .color(color), style: StrokeStyle(lineWidth: 0.5, dash: [1, 4]))
                var cross = Path()
                cross.move(to: CGPoint(x: 90, y: 4)); cross.addLine(to: CGPoint(x: 90, y: 176))
                cross.move(to: CGPoint(x: 4, y: 90)); cross.addLine(to: CGPoint(x: 176, y: 90))
                ctx.stroke(cross, with: .color(color), lineWidth: 0.4)
            case .hero:
                var sword = Path()
                sword.move(to: CGPoint(x: 90, y: 10)); sword.addLine(to: CGPoint(x: 90, y: 160))
                sword.move(to: CGPoint(x: 74, y: 40)); sword.addLine(to: CGPoint(x: 106, y: 40))
                ctx.stroke(sword, with: .color(color), lineWidth: 0.9)
                ctx.stroke(Path.circle(c, 70), with: .color(color), lineWidth: 0.6)
                ctx.stroke(Path.circle(c, 76), with: .color(color), lineWidth: 0.4)
            }
        }
        .accessibilityHidden(true)
    }
}

/// The large art on the ring screen. `progress` (0…1) is the mini-game progress and grows the cracks
/// or the heartbeat; `phase` (0…1 within a beat) drives the pulsing parts.
struct RingArt: View {
    let id: ScenarioID
    let theme: ScenarioTheme
    var progress: Double
    var phase: Double

    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width, size.height) / 300
            ctx.translateBy(x: (size.width - 300 * s) / 2, y: (size.height - 300 * s) / 2)
            ctx.scaleBy(x: s, y: s)
            switch id {
            case .dark: drawDark(&ctx)
            case .isekai: drawIsekai(&ctx)
            case .hero: drawHero(&ctx)
            }
        }
        .accessibilityHidden(true)
    }

    private func drawDark(_ ctx: inout GraphicsContext) {
        let c = CGPoint(x: 150, y: 150)
        ctx.stroke(Path.circle(c, 138), with: .color(theme.dim), lineWidth: 1)
        var spin = ctx
        spin.translateBy(x: 150, y: 150); spin.rotate(by: .degrees(phase * 12)); spin.translateBy(x: -150, y: -150)
        spin.stroke(Path.circle(c, 118), with: .color(theme.deep), style: StrokeStyle(lineWidth: 1.2, dash: [3, 6]))
        ctx.stroke(Path.circle(c, 92), with: .color(theme.deep), lineWidth: 0.8)
        ctx.stroke(Path.poly([(150, 40), (245, 205), (55, 205)]), with: .color(Color(hex: 0x7A2236)), lineWidth: 0.8)
        ctx.stroke(Path.poly([(150, 260), (55, 95), (245, 95)]), with: .color(Color(hex: 0x7A2236)), lineWidth: 0.8)
        ctx.fill(Path.circle(c, 44), with: .color(theme.card))
        ctx.stroke(Path.circle(c, 44), with: .color(theme.deep), lineWidth: 1)
        // Cracks spread from the impact point as the user lands hits.
        let cracks: [[(Double, Double)]] = [
            [(176, 112), (190, 84), (206, 76)], [(190, 84), (198, 58)], [(176, 112), (214, 104), (238, 112)],
            [(214, 104), (232, 86)], [(176, 112), (184, 138), (206, 150)], [(184, 138), (178, 162)],
            [(176, 112), (150, 96), (124, 70)], [(150, 96), (112, 104)], [(176, 112), (150, 150), (120, 196)],
            [(150, 150), (96, 160)]
        ]
        let shown = Int((Double(cracks.count) * progress).rounded(.up))
        for crack in cracks.prefix(max(shown, 2)) {
            ctx.stroke(Path.line(crack), with: .color(theme.ink.opacity(0.92)),
                       style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
        }
        ctx.fill(Path.circle(CGPoint(x: 176, y: 112), 5), with: .color(theme.ink))
        if progress > 0 {
            ctx.fill(Path.circle(c, 44 + 90 * progress), with: .color(theme.ink.opacity(0.05 * progress)))
        }
    }

    private func drawIsekai(_ ctx: inout GraphicsContext) {
        let c = CGPoint(x: 150, y: 150)
        let gold = Color(hex: 0xB9A373)
        ctx.stroke(Path.circle(c, 140), with: .color(Color(hex: 0xC9C2B0)), lineWidth: 0.8)
        ctx.stroke(Path.circle(c, 112), with: .color(theme.deep), style: StrokeStyle(lineWidth: 0.8, dash: [1, 5]))
        ctx.stroke(Path.circle(c, 84 + 6 * (1 - phase)), with: .color(gold.opacity(0.4 + 0.6 * (1 - phase))), lineWidth: 1)
        ctx.fill(Path.circle(c, 56), with: .color(Color(hex: 0xFBF9F4)))
        ctx.stroke(Path.circle(c, 56), with: .color(gold), lineWidth: 0.8)
        var ticks = Path()
        for (a, b) in [((150.0, 6.0), (150.0, 38.0)), ((150, 262), (150, 294)), ((8, 150), (40, 150)), ((260, 150), (292, 150))] {
            ticks.move(to: CGPoint(x: a.0, y: a.1)); ticks.addLine(to: CGPoint(x: b.0, y: b.1))
        }
        ctx.stroke(ticks, with: .color(gold), lineWidth: 0.8)
        // The flat ECG line gains one beat per successful tap.
        let beats = Int((5 * progress).rounded())
        var ecg = Path()
        ecg.move(to: CGPoint(x: 14, y: 150))
        let slots = 5
        for i in 0..<slots {
            let x0 = 14 + Double(i) * 54.4
            if i < beats || (i == 0 && beats == 0) {
                let h = i < beats ? 1.0 : 0.35
                ecg.addLine(to: CGPoint(x: x0 + 14, y: 150))
                ecg.addLine(to: CGPoint(x: x0 + 20, y: 150 - 30 * h))
                ecg.addLine(to: CGPoint(x: x0 + 28, y: 150 + 30 * h))
                ecg.addLine(to: CGPoint(x: x0 + 34, y: 150 - 8 * h))
                ecg.addLine(to: CGPoint(x: x0 + 38, y: 150))
            }
            ecg.addLine(to: CGPoint(x: x0 + 54.4, y: 150))
        }
        ctx.stroke(ecg, with: .color(theme.ink), style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
        ctx.fill(Path.circle(c, 4 + 3 * (1 - phase)), with: .color(theme.accent))
    }

    private func drawHero(_ ctx: inout GraphicsContext) {
        let c = CGPoint(x: 150, y: 150)
        let bronze = theme.deep
        ctx.stroke(Path.circle(c, 138), with: .color(theme.darker), lineWidth: 1)
        ctx.stroke(Path.circle(c, 126), with: .color(bronze), lineWidth: 0.8)
        ctx.stroke(Path.circle(c, 120), with: .color(bronze), lineWidth: 0.5)
        for (x, y) in [(150.0, 34.0), (150, 266), (34, 150), (266, 150)] {
            ctx.stroke(Path.poly([(x, y - 10), (x + 8, y), (x, y + 10), (x - 8, y)]), with: .color(bronze), lineWidth: 0.8)
        }
        ctx.fill(Path.poly([(96, 236), (204, 236), (190, 206), (110, 206)]), with: .color(Color(hex: 0x1E1711)))
        ctx.stroke(Path.poly([(96, 236), (204, 236), (190, 206), (110, 206)]), with: .color(theme.dim), lineWidth: 1)
        let rise = 18 * progress
        var sword = Path()
        sword.move(to: CGPoint(x: 150, y: 62 - rise)); sword.addLine(to: CGPoint(x: 150, y: 206))
        sword.move(to: CGPoint(x: 128, y: 92 - rise)); sword.addLine(to: CGPoint(x: 172, y: 92 - rise))
        ctx.stroke(sword, with: .color(theme.ink), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        ctx.fill(Path.poly([(150, 62 - rise), (146, 54 - rise), (150, 46 - rise), (154, 54 - rise)]), with: .color(theme.ink))
        let cracks: [[(Double, Double)]] = [
            [(136, 206), (128, 222), (118, 228)], [(128, 222), (132, 236)], [(164, 206), (172, 218), (186, 222)],
            [(172, 218), (170, 236)], [(150, 206), (146, 222), (154, 236)], [(110, 210), (100, 196), (84, 192)],
            [(190, 210), (202, 194), (218, 190)]
        ]
        let shown = Int((Double(cracks.count) * progress).rounded(.up))
        for crack in cracks.prefix(max(shown, 4)) {
            ctx.stroke(Path.line(crack), with: .color(theme.accent), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
        }
        if progress > 0 {
            ctx.fill(Path.circle(CGPoint(x: 150, y: 206), 30 + 70 * progress), with: .color(theme.accent.opacity(0.08 * progress)))
        }
    }
}

/// A few faint stars behind the home screen.
struct StarField: View {
    var body: some View {
        Canvas { ctx, size in
            let stars: [(Double, Double, Double, Double)] = [
                (0.11, 0.14, 1.0, 0.5), (0.77, 0.07, 1.2, 0.6), (0.9, 0.2, 0.8, 0.4), (0.31, 0.05, 0.8, 0.35),
                (0.54, 0.11, 0.7, 0.3), (0.18, 0.27, 0.9, 0.3), (0.64, 0.24, 0.6, 0.25), (0.42, 0.3, 0.6, 0.2)
            ]
            for (x, y, r, a) in stars {
                ctx.fill(Path.circle(CGPoint(x: x * size.width, y: y * size.height), r), with: .color(Theme.ink.opacity(a)))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The gold horizon: the app's mark for the border between night and morning.
struct HorizonLine: View {
    var body: some View {
        HStack(spacing: 12) {
            Rectangle().fill(Theme.gold.opacity(0.55)).frame(height: 1)
            Circle().fill(Theme.gold).frame(width: 7, height: 7)
            Rectangle().fill(Theme.gold.opacity(0.55)).frame(width: 40, height: 1)
        }
        .accessibilityHidden(true)
    }
}

extension Path {
    static func circle(_ c: CGPoint, _ r: Double) -> Path {
        Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
    }

    static func poly(_ points: [(Double, Double)]) -> Path {
        var p = Path()
        guard let first = points.first else { return p }
        p.move(to: CGPoint(x: first.0, y: first.1))
        for pt in points.dropFirst() { p.addLine(to: CGPoint(x: pt.0, y: pt.1)) }
        p.closeSubpath()
        return p
    }

    static func line(_ points: [(Double, Double)]) -> Path {
        var p = Path()
        guard let first = points.first else { return p }
        p.move(to: CGPoint(x: first.0, y: first.1))
        for pt in points.dropFirst() { p.addLine(to: CGPoint(x: pt.0, y: pt.1)) }
        return p
    }
}
