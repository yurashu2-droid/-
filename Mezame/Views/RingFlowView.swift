import SwiftUI

/// Full-screen flow for one ring: the drama + mini-game, then the ending that moment earned.
struct RingFlowView: View {
    @EnvironmentObject private var store: AppStore
    let session: RingSession
    @State private var result: WakeResult?

    var body: some View {
        ZStack {
            if let result {
                ResultView(result: result).transition(.opacity)
            } else {
                RingingView(session: session) { score in
                    store.audio.stopDrama()
                    if let r = store.finish(session, score: score) {
                        withAnimation(.easeInOut(duration: 0.6)) { result = r }
                        store.audio.playEnding(r.ending)
                    }
                }
                .transition(.opacity)
            }
        }
        .statusBarHidden(result == nil)
        .persistentSystemOverlays(.hidden)
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }
}

struct RingingView: View {
    @EnvironmentObject private var store: AppStore
    let session: RingSession
    let onCleared: (GameScore) -> Void
    @StateObject private var game: MiniGame
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(session: RingSession, onCleared: @escaping (GameScore) -> Void) {
        self.session = session
        self.onCleared = onCleared
        _game = StateObject(wrappedValue: MiniGame(kind: session.scenario.minigame))
    }

    private var scenario: Scenario { session.scenario }
    private var theme: ScenarioTheme { .of(scenario.id) }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { ctx in
            let elapsed = ctx.date.timeIntervalSince(session.ringStart)
            VStack(spacing: 0) {
                clock(elapsed: elapsed)
                RingArt(id: scenario.id, theme: theme, progress: game.progress, phase: game.phase)
                    .frame(width: 240, height: 240)
                    .padding(.top, 20)
                    .offset(x: shakeOffset)
                    .animation(.spring(duration: 0.18, bounce: 0.6), value: game.kick)
                subtitles
                    .frame(minHeight: 112, alignment: .top)
                    .padding(.top, 4)
                boundary(elapsed: elapsed).padding(.top, 8)
                Spacer(minLength: 12)
                Text(game.instruction).font(.system(size: 13)).foregroundStyle(theme.ink)
                GamePad(game: game, theme: theme).padding(.top, 10)
                progressRow.padding(.top, 10)
                if store.canSnooze {
                    Button { Task { game.end(); await store.snooze() } } label: {
                        Text("スヌーズ 5分（あと\(WakeJudge.maxSnoozes - session.snoozes)回）")
                            .font(.system(size: 14)).foregroundStyle(theme.sub)
                            .padding(.horizontal, 20).frame(minHeight: 44)
                            .overlay(Capsule().stroke(theme.cardLine))
                    }
                    .padding(.top, 8)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .foregroundStyle(theme.ink)
        .background(theme.ground.ignoresSafeArea())
        .preferredColorScheme(theme.isLight ? .light : .dark)
        .onAppear {
            store.audio.startDrama(scenario, ringStart: session.ringStart)
            game.begin(audio: store.audio, onDone: onCleared)
            #if DEBUG
            Demo.autoplay(game)
            #endif
        }
        .onDisappear { game.end() }
    }

    private var shakeOffset: CGFloat {
        guard !reduceMotion, game.kind != .heartbeat else { return 0 }
        return game.kick % 2 == 0 ? 0 : (game.kind == .punch ? 6 : 3)
    }

    private func clock(elapsed: Double) -> some View {
        let f = DateFormatter()
        f.dateFormat = "H:mm"
        let s = max(0, Int(elapsed))
        return VStack(spacing: 2) {
            Text(f.string(from: session.ringStart)).font(Theme.numerals(44)).monospacedDigit()
            Text(session.isTest ? "テスト・鳴ってから \(s / 60):\(String(format: "%02d", s % 60))"
                                : "鳴ってから \(s / 60):\(String(format: "%02d", s % 60))")
                .font(.system(size: 13)).foregroundStyle(theme.sub).monospacedDigit()
        }
    }

    private var subtitles: some View {
        let line = scenario.subtitle(at: store.audio.dramaTime)
        return VStack(spacing: 8) {
            if let prev = line.previous {
                Text(prev.text).font(Theme.mincho(14, bold: false)).foregroundStyle(theme.sub.opacity(0.7))
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            if let cur = line.current {
                Text(cur.who).font(.system(size: 12)).tracking(2.4).foregroundStyle(theme.accent).padding(.top, 4)
                Text(cur.text)
                    .font(Theme.mincho(cur.text.count <= 9 ? 32 : 23))
                    .lineSpacing(6)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.7)
                    .id(cur.t)
                    .transition(.opacity.combined(with: .offset(y: 6)))
            }
        }
        .animation(.easeOut(duration: 0.35), value: line.current?.t)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    /// "If you wake now…" bar: four zones and a needle for the current moment.
    private func boundary(elapsed: Double) -> some View {
        let rank = WakeJudge.rank(elapsed: elapsed, zones: scenario.zones, snoozes: session.snoozes)
        let ending = scenario.ending(rank: rank)
        let known = ending.map { store.collection.has($0.id) } ?? false
        let z = scenario.zones
        let widths = [z[0], z[1] - z[0], z[2] - z[1]].map { $0 / z[2] * 0.82 } + [0.18]
        let colors: [Color] = [theme.accent, theme.accent.opacity(0.65), theme.dim, theme.darker]
        let labels = ["★★★", "★★", "★", scenario.ending(rank: 0)?.title ?? ""]
        return VStack(spacing: 0) {
            HStack {
                Text("結末の境界").foregroundStyle(theme.sub)
                Spacer()
                Text("いま目覚めると ").foregroundStyle(theme.ink)
                + Text(ending?.stars ?? "").foregroundStyle(theme.accent)
                + Text(" \(known ? (ending?.title ?? "") : "未発見")").foregroundStyle(theme.ink)
            }
            .font(.system(size: 12))
            GeometryReader { geo in
                let w = geo.size.width - 9
                ZStack(alignment: .leading) {
                    HStack(spacing: 3) {
                        ForEach(0..<4, id: \.self) { i in
                            Capsule().fill(colors[i]).frame(width: w * widths[i], height: 4)
                                .opacity(i == 3 - rank ? 1 : 0.55)
                        }
                    }
                    Capsule().fill(theme.ink).frame(width: 2, height: 24)
                        .offset(x: geo.size.width * WakeJudge.barPosition(elapsed: elapsed, zones: z) - 1)
                        .animation(.linear(duration: 0.25), value: elapsed)
                }
                .frame(height: 28)
            }
            .frame(height: 28)
            .padding(.top, 8)
            GeometryReader { geo in
                let w = geo.size.width - 9
                HStack(spacing: 3) {
                    ForEach(0..<4, id: \.self) { i in
                        Text(labels[i]).frame(width: w * widths[i], alignment: i == 3 ? .trailing : .leading)
                    }
                }
            }
            .frame(height: 14)
            .font(.system(size: 11))
            .foregroundStyle(theme.sub.opacity(0.85))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("いま目覚めると\(ending?.stars ?? "")、\(known ? (ending?.title ?? "") : "未発見")の結末")
    }

    private var progressRow: some View {
        HStack(spacing: 10) {
            if game.kind == .seal {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(theme.darker)
                        Capsule().fill(theme.accent).frame(width: geo.size.width * game.progress)
                    }
                }
                .frame(width: 98, height: 4)
            } else {
                HStack(spacing: 5) {
                    ForEach(0..<MiniGame.timingGoal, id: \.self) { i in
                        Capsule().fill(i < game.hits ? theme.accent : theme.darker).frame(width: 18, height: 4)
                    }
                }
            }
            Text(game.progressLabel).font(.system(size: 12)).foregroundStyle(theme.sub).monospacedDigit()
        }
    }
}
