import SwiftUI

/// Drives one of the three waking mini-games. Every game needs the eyes open:
/// punch and heartbeat are timing taps, seal is aimed mashing on a moving crack.
@MainActor
final class MiniGame: ObservableObject {
    let kind: MiniGameKind
    @Published private(set) var phase: Double = 0          // 0…1 inside the current beat
    @Published private(set) var progress: Double = 0
    @Published private(set) var hits = 0
    @Published private(set) var perfects = 0
    @Published private(set) var taps = 0
    @Published private(set) var judgement: String?
    @Published private(set) var judgementTick = 0
    @Published private(set) var kick: Int = 0               // bumps on every hit, for shake / pulse
    @Published private(set) var target = CGPoint(x: 0.62, y: 0.38)  // seal: unit-square position
    @Published private(set) var done = false

    static let timingGoal = 5
    private let start = Date()
    private var timer: Timer?
    private var lastBeat = -1
    private var lastHitBeat = -99
    private var lastMove = Date()
    private weak var audio: AudioDirector?
    private var onDone: ((GameScore) -> Void)?

    var period: Double { kind == .punch ? 1.2 : 0.9 }

    init(kind: MiniGameKind) { self.kind = kind }

    func begin(audio: AudioDirector, onDone: @escaping (GameScore) -> Void) {
        self.audio = audio
        self.onDone = onDone
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }

    func end() { timer?.invalidate(); timer = nil }

    private var beats: Double { Date().timeIntervalSince(start) / period }

    private func tick() {
        guard !done else { return }
        let b = beats
        phase = b - floor(b)
        let index = Int(floor(b))
        if index != lastBeat {
            lastBeat = index
            // The beat you have to match: the friend's fist outside, or the heart monitor.
            switch kind {
            case .punch: audio?.play("sfx_miss", volume: 0.35); Haptics.soft()
            case .heartbeat: audio?.play("sfx_beep", volume: 0.7)
            case .seal: break
            }
        }
        if kind == .seal, Date().timeIntervalSince(lastMove) > 1.4 { moveTarget() }
    }

    /// `point` is the tap location inside the pad (only used by seal), `size` the pad size.
    func tap(at point: CGPoint, in size: CGSize) {
        guard !done else { return }
        taps += 1
        switch kind {
        case .punch, .heartbeat: timingTap()
        case .seal: sealTap(at: point, in: size)
        }
    }

    private func timingTap() {
        let b = beats
        let nearest = Int(b.rounded())
        let error = abs(b - Double(nearest)) * period
        let perfectWindow = kind == .punch ? 0.11 : 0.12
        let goodWindow = kind == .punch ? 0.22 : 0.2
        guard error <= goodWindow, nearest != lastHitBeat, nearest > 0 else {
            say(kind == .punch ? "はずれ" : "まだ……")
            audio?.play("sfx_miss", volume: 0.5)
            return
        }
        lastHitBeat = nearest
        let perfect = error <= perfectWindow
        hits += 1
        if perfect { perfects += 1 }
        progress = Double(hits) / Double(Self.timingGoal)
        kick += 1
        if kind == .punch {
            audio?.play(perfect ? "sfx_perfect" : "sfx_hit")
            say(perfect ? "ピッタリ！" : "いい！")
        } else {
            audio?.play("sfx_heart")
            say(perfect ? "トクン" : "とくん")
        }
        Haptics.hit(perfect: perfect)
        if hits >= Self.timingGoal { finish() }
    }

    private func sealTap(at point: CGPoint, in size: CGSize) {
        let tx = target.x * size.width, ty = target.y * size.height
        let onCrack = hypot(point.x - tx, point.y - ty) <= 30
        if onCrack {
            perfects += 1
            hits += 1
            progress = min(1, progress + 0.085)
            audio?.play("sfx_stone")
            Haptics.hit(perfect: true)
            say("×\(hits)")
            moveTarget()
        } else {
            progress = min(1, progress + 0.018)
            audio?.play("sfx_stone", volume: 0.45)
            Haptics.hit(perfect: false)
        }
        kick += 1
        if progress >= 1 { finish() }
    }

    private func moveTarget() {
        lastMove = Date()
        // Keep the crack inside the stone circle and away from where it just was.
        var next = target
        for _ in 0..<8 {
            let a = Double.random(in: 0..<(2 * .pi)), r = Double.random(in: 0.12...0.3)
            next = CGPoint(x: 0.5 + r * cos(a), y: 0.5 + r * sin(a))
            if hypot(next.x - target.x, next.y - target.y) > 0.18 { break }
        }
        withAnimation(.spring(duration: 0.25)) { target = next }
    }

    private func say(_ text: String) {
        judgement = text
        judgementTick += 1
    }

    private func finish() {
        done = true
        end()
        audio?.play(kind == .heartbeat ? "sfx_awaken" : "sfx_shatter")
        Haptics.success()
        let label: String
        switch kind {
        case .punch, .heartbeat: label = "ピッタリ \(perfects) / \(Self.timingGoal)"
        case .seal: label = "命中 \(perfects) 回"
        }
        let score = GameScore(hits: hits, perfects: perfects, taps: taps, label: label)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { [weak self] in self?.onDone?(score) }
    }

    var instruction: String {
        switch kind {
        case .punch: return "拳が届く瞬間に、内側から叩け"
        case .heartbeat: return "鼓動に合わせて、心臓を動かせ"
        case .seal: return "光るヒビを狙って、連打で封印を割れ"
        }
    }

    var padLabel: String {
        switch kind {
        case .punch: return "叩く"
        case .heartbeat: return "鼓動に合わせてタップ"
        case .seal: return "封印を叩く"
        }
    }

    var progressLabel: String {
        switch kind {
        case .punch: return "闇のヒビ \(hits) / \(Self.timingGoal)"
        case .heartbeat: return "鼓動 \(hits) / \(Self.timingGoal)"
        case .seal: return "封印 \(Int(progress * 100))%"
        }
    }
}

/// The tappable pad under the subtitles, drawn per game.
struct GamePad: View {
    @ObservedObject var game: MiniGame
    let theme: ScenarioTheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let size: CGFloat = 132

    var body: some View {
        ZStack {
            switch game.kind {
            case .punch: punch
            case .heartbeat: heart
            case .seal: seal
            }
            if let j = game.judgement {
                Text(j).font(.system(size: 14, weight: .bold)).tracking(0.8)
                    .foregroundStyle(theme.isLight ? Color(hex: 0x8A6D2A) : Theme.gold)
                    .offset(x: size / 2 + 34, y: -size / 2 + 14)
                    .id(game.judgementTick)
                    .transition(.asymmetric(insertion: .scale(scale: 0.6).combined(with: .opacity), removal: .opacity))
            }
        }
        .frame(width: size, height: size)
        .contentShape(Circle())
        .gesture(SpatialTapGesture().onEnded { value in game.tap(at: value.location, in: CGSize(width: size, height: size)) })
        .accessibilityElement()
        .accessibilityLabel(game.padLabel)
        .accessibilityValue(game.progressLabel)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { game.tap(at: CGPoint(x: game.target.x * size, y: game.target.y * size), in: CGSize(width: size, height: size)) }
        .scaleEffect(reduceMotion ? 1 : (game.kind == .heartbeat ? 1 + 0.05 * (1 - game.phase) : 1))
        .animation(.easeOut(duration: 0.18), value: game.judgementTick)
    }

    private var punch: some View {
        // The outer ring closes in on the target once per beat; tap when they meet.
        let closing = 40 + 24 * (1 - game.phase)
        return ZStack {
            Circle().stroke(theme.accent.opacity(0.85), lineWidth: 2).frame(width: closing * 2 + 4, height: closing * 2 + 4)
            Circle().fill(theme.card).frame(width: 84, height: 84)
            Circle().stroke(theme.deep, lineWidth: 1.5).frame(width: 84, height: 84)
            ForEach(0..<4) { i in
                Capsule().fill(theme.deep).frame(width: 1.4, height: 10)
                    .offset(y: -36).rotationEffect(.degrees(Double(i) * 90))
            }
            Text("叩け").font(Theme.mincho(22)).foregroundStyle(theme.ink)
        }
    }

    private var heart: some View {
        ZStack {
            Circle().stroke(theme.deep.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [2, 4]))
                .frame(width: 118 + 10 * (1 - game.phase), height: 118 + 10 * (1 - game.phase))
            Circle().stroke(theme.accent, lineWidth: 2).frame(width: 98, height: 98)
            Circle().fill(Color(hex: 0xFBF9F4)).frame(width: 82, height: 82)
            Circle().stroke(Color(hex: 0xB9A373), lineWidth: 1).frame(width: 82, height: 82)
            Image(systemName: game.hits > 0 ? "heart.fill" : "heart")
                .font(.system(size: 30, weight: .light))
                .foregroundStyle(theme.accent)
                .scaleEffect(1 + 0.18 * max(0, 1 - game.phase * 4))
        }
    }

    private var seal: some View {
        ZStack {
            Circle().stroke(theme.darker, lineWidth: 3)
            Circle().trim(from: 0, to: game.progress).stroke(theme.accent, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.15), value: game.progress)
            Circle().fill(Color(hex: 0x1E1711)).padding(10)
            Circle().stroke(theme.dim, lineWidth: 1).padding(10)
            GeometryReader { geo in
                let p = CGPoint(x: game.target.x * geo.size.width, y: game.target.y * geo.size.height)
                ZStack {
                    Circle().stroke(Color(hex: 0xF2A66B), lineWidth: 1.6).frame(width: 22, height: 22)
                    Circle().fill(Color(hex: 0xF2A66B)).frame(width: 7, height: 7)
                    Circle().fill(Color(hex: 0xF2A66B).opacity(0.25)).frame(width: 38, height: 38)
                        .scaleEffect(1 + 0.2 * sin(game.phase * 2 * .pi))
                }
                .position(p)
            }
        }
    }
}
