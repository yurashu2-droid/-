import SwiftUI
import UIKit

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
    @Published private(set) var target = MiniGame.cracks[0]
    @Published private(set) var done = false

    static let timingGoal = 5
    /// seal: where the glowing crack can appear, as fractions of the ring picture (stone, blade, chains).
    static let cracks = [(196, 408), (152, 428), (244, 430), (112, 440), (284, 440), (195, 350), (92, 317), (306, 285)]
        .map { CGPoint(x: Double($0.0) / RingArt.size.width, y: Double($0.1) / RingArt.size.height) }
    private let start = Pace.now
    private var timer: Timer?
    private var lastBeat = -1
    private var lastHitBeat = -99
    private var lastMove = Pace.now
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

    private var beats: Double { Pace.now.timeIntervalSince(start) / period }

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
        if kind == .seal, Pace.now.timeIntervalSince(lastMove) > 1.4 { moveTarget() }
    }

    /// The button below the picture. For the seal it lands beside the crack, except with VoiceOver.
    func strike() {
        let aim = UIAccessibility.isVoiceOverRunning ? target : CGPoint(x: -1, y: -1)
        tap(at: CGPoint(x: aim.x * RingArt.size.width, y: aim.y * RingArt.size.height), in: RingArt.size)
    }

    /// `point` is the tap location inside the picture (only used by seal), `size` the picture's size.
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
        land(perfect: error <= perfectWindow)
    }

    private func land(perfect: Bool) {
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

    #if DEBUG
    /// A perfect hit whatever the beat says, for recordings.
    func demoHit() {
        if kind == .seal { tap(at: CGPoint(x: target.x * RingArt.size.width, y: target.y * RingArt.size.height), in: RingArt.size) } else { taps += 1; land(perfect: true) }
    }
    #endif

    private func sealTap(at point: CGPoint, in size: CGSize) {
        let tx = target.x * size.width, ty = target.y * size.height
        let onCrack = hypot(point.x - tx, point.y - ty) <= 46
        if onCrack {
            perfects += 1
            hits += 1
            progress = min(1, progress + 0.085)
            audio?.play("sfx_stone")
            Haptics.hit(perfect: true)
            say("×\(hits)")
            moveTarget()
        } else {
            progress = min(1, progress + 0.035)
            audio?.play("sfx_stone", volume: 0.45)
            Haptics.hit(perfect: false)
        }
        kick += 1
        if progress >= 1 { finish() }
    }

    private func moveTarget() {
        lastMove = Pace.now
        let next = Self.cracks.filter { $0 != target }.randomElement() ?? target
        withAnimation(.spring(duration: 0.25).paced) { target = next }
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
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9 * Pace.slow) { [weak self] in self?.onDone?(score) }
    }

    /// What is left to do, next to the button.
    var remaining: String {
        kind == .seal ? "あと\(Int(((1 - progress) * 10).rounded(.up)))割" : "あと\(Self.timingGoal - hits)回"
    }
}
