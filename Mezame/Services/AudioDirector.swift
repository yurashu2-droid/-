import AVFoundation
import Foundation

/// Plays the alarm drama in sync with "seconds since the ring started", loops its late section,
/// and fires short mini-game sounds.
@MainActor
final class AudioDirector: ObservableObject {
    @Published private(set) var dramaTime: Double = 0

    private var drama: AVAudioPlayer?
    private var clip: AVAudioPlayer?
    private var sfx: [String: [AVAudioPlayer]] = [:]
    private var timer: Timer?
    private var scenario: Scenario?
    private var ringStart = Date()

    /// Recording runs on machines without a sound device.
    private var silent: Bool {
        #if DEBUG
        return Demo.active
        #else
        return false
        #endif
    }

    init() {
        guard !silent else { return }
        for name in ["sfx_hit", "sfx_perfect", "sfx_miss", "sfx_heart", "sfx_beep", "sfx_stone", "sfx_shatter", "sfx_awaken"] {
            guard let url = Bundle.main.url(forResource: name, withExtension: "wav") else { continue }
            // A few players per sound so fast taps can overlap.
            sfx[name] = (0..<3).compactMap { _ in
                let p = try? AVAudioPlayer(contentsOf: url)
                p?.prepareToPlay()
                return p
            }
        }
    }

    private func activateSession() {
        guard !silent else { return }
        // .playback keeps the drama audible with the silent switch on — this is an alarm.
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [])
        try? AVAudioSession.sharedInstance().setActive(true)
    }

    func startDrama(_ scenario: Scenario, ringStart: Date) {
        stopAll()
        activateSession()
        self.scenario = scenario
        self.ringStart = ringStart
        if !silent, let url = Bundle.main.url(forResource: "\(scenario.id.rawValue)_drama", withExtension: "m4a"),
           let player = try? AVAudioPlayer(contentsOf: url) {
            player.prepareToPlay()
            player.currentTime = scenario.dramaTime(elapsed: Pace.now.timeIntervalSince(ringStart))
            player.play()
            drama = player
        }
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }

    private func tick() {
        guard let scenario else { return }
        let target = scenario.dramaTime(elapsed: Pace.now.timeIntervalSince(ringStart))
        dramaTime = target
        guard let drama else { return }
        // Jump back into the loop when the file ends or drifts.
        if !drama.isPlaying || abs(drama.currentTime - target) > 0.6 {
            drama.currentTime = target
            if !drama.isPlaying { drama.play() }
        }
    }

    /// Ducks the drama while the ending clip plays.
    func fadeDrama(to volume: Float, over seconds: TimeInterval) {
        drama?.setVolume(volume, fadeDuration: seconds)
    }

    func play(_ name: String, volume: Float = 1) {
        guard let pool = sfx[name], let player = pool.first(where: { !$0.isPlaying }) ?? pool.first else { return }
        player.volume = volume
        player.currentTime = 0
        player.play()
    }

    func playEnding(_ ending: Ending) {
        activateSession()
        guard !silent, let url = Bundle.main.url(forResource: ending.id, withExtension: "m4a"),
              let player = try? AVAudioPlayer(contentsOf: url) else { return }
        player.play()
        clip = player
    }

    func stopDrama() {
        timer?.invalidate(); timer = nil
        drama?.setVolume(0, fadeDuration: 0.6)
        let old = drama
        drama = nil
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { old?.stop() }
    }

    func stopAll() {
        timer?.invalidate(); timer = nil
        drama?.stop(); drama = nil
        clip?.stop(); clip = nil
    }
}
