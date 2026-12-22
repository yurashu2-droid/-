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
                        withAnimation(.easeOut(duration: 0.25).paced) { result = r }
                        store.audio.playEnding(r.ending)
                    }
                }
                .transition(.opacity)
            }
        }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        #if DEBUG
        .overlay { if Demo.filming { TimeStrip() } }
        #endif
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            #if DEBUG
            result = result ?? Demo.result(session)
            #endif
        }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }
}

struct RingingView: View {
    @EnvironmentObject private var store: AppStore
    let session: RingSession
    let onCleared: (GameScore) -> Void
    /// Not observed here: it changes 60 times a second, and only the picture and the button need that.
    @State private var game: MiniGame
    @State private var call: Call?

    /// Big words that cut across the screen for a moment.
    struct Call: Equatable { var id = UUID(); var text: String; var last = false }

    init(session: RingSession, onCleared: @escaping (GameScore) -> Void) {
        self.session = session
        self.onCleared = onCleared
        _game = State(initialValue: MiniGame(kind: session.scenario.minigame))
    }

    private var scenario: Scenario { session.scenario }

    var body: some View {
        GeometryReader { geo in
            let safe = geo.safeAreaInsets
            let size = CGSize(width: geo.size.width, height: geo.size.height + safe.top + safe.bottom)
            let bottom = max(safe.bottom - 8, 10)
            let small = size.height < 700, panel: CGFloat = small ? 312 : 356
            TimelineView(.periodic(from: .now, by: 0.1)) { _ in
                let elapsed = max(0, Pace.now.timeIntervalSince(session.ringStart))
                let stage = scenario.stage(elapsed: elapsed, snoozes: session.snoozes)
                let palette = stage == 3 ? Palette.overslept : Palette.of(scenario.id)
                VStack(spacing: 0) {
                    stagePicture(size: CGSize(width: size.width, height: size.height - panel - bottom), palette: palette, elapsed: elapsed)
                        .overlay(alignment: .top) { header(elapsed: elapsed, palette: palette).padding(.top, max(safe.top, 14)) }
                    controls(elapsed: elapsed, stage: stage, palette: palette, small: small)
                        .frame(height: panel, alignment: .top).padding(.bottom, bottom)
                }
                .foregroundStyle(palette.ink)
                .background(palette.ground)
                .onChange(of: stage, initial: true) { _, now in call = Call(text: scenario.calls[now]) }
                .overlay {
                    if let call {
                        CutIn(call: call, palette: palette, width: size.width) { if self.call == call { self.call = nil } }
                            .id(call.id)
                    }
                }
            }
            .ignoresSafeArea()
        }
        .preferredColorScheme(.dark)
        .onAppear {
            store.audio.startDrama(scenario, ringStart: session.ringStart)
            game.begin(audio: store.audio, onDone: onCleared)
            #if DEBUG
            Demo.autoplay(game)
            #endif
        }
        .onReceive(game.$done) { if $0 { call = Call(text: scenario.awake, last: true) } }
        .onDisappear { game.end() }
    }

    // MARK: picture

    private func stagePicture(size: CGSize, palette: Palette, elapsed: Double) -> some View {
        // The design space is 390 wide with its torn edge at y = 462; small phones lose some of the empty top.
        let k = size.width / 390
        // The last seconds before oversleeping: violet fire climbs the picture.
        let burn = min(1, max(0, (elapsed - scenario.zones[2] + 12) / 12))
        return ZStack(alignment: .bottom) {
            if scenario.id == .hero {
                // Drawn once into a square that still covers the corners when turned, then only turned.
                let side = hypot(size.width, size.height)
                palette.main.overlay {
                    Rays(count: 22, width: 0.09).fill(palette.deep).frame(width: side, height: side).drawingGroup().turning(every: 200)
                }
            } else {
                palette.ground
            }
            RingArt(story: scenario.id, palette: palette, game: game)
                .onTouchDown { game.tap(at: $0, in: RingArt.size) }
                .scaleEffect(k, anchor: .bottom)
                .frame(width: size.width, height: size.height, alignment: .bottom)
                .offset(y: 18 * k)
            Image("flames").resizable().frame(width: size.width, height: 260 * k)
                .scaleEffect(y: burn, anchor: .bottom).opacity(elapsed >= scenario.zones[2] ? 0 : 1)
                .allowsHitTesting(false).accessibilityHidden(true)
            TornEdge().fill(palette.ground).frame(height: 22).offset(y: 2)
        }
        .frame(width: size.width, height: size.height)
        .clipped()
    }

    private func header(elapsed: Double, palette: Palette) -> some View {
        let onArt = scenario.id == .hero, ink = onArt ? palette.onMain : palette.ink, halo = onArt ? palette.main : palette.ground
        let line = scenario.subtitle(at: store.audio.dramaTime).current
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                Outlined(text: Self.clock.string(from: Pace.now), font: Font.clockName, size: 70, fill: ink, line: halo, width: 8, tight: true)
                    .padding(.top, 6)
                Spacer()
                VStack(alignment: .trailing, spacing: -2) {
                    Text(session.isTest ? "おためし・鳴ってから" : "鳴ってから").font(.gothic(14))
                    Text("\(Int(elapsed))秒").font(.gothic(32, .black)).monospacedDigit()
                }
                .foregroundStyle(ink)
            }
            if let line {
                Subtitle(cue: line, ink: ink, halo: halo).id(line.t).transition(.opacity)
            }
        }
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(.easeOut(duration: 0.15).paced, value: line?.t)
        .allowsHitTesting(false)
    }

    private static let clock: DateFormatter = { let f = DateFormatter(); f.dateFormat = "H:mm"; return f }()

    // MARK: controls

    private func controls(elapsed: Double, stage: Int, palette: Palette, small: Bool) -> some View {
        let fate = scenario.fate(elapsed: elapsed, snoozes: session.snoozes)
        return VStack(spacing: 0) {
            VStack(spacing: 0) {
                ForEach(fate, id: \.self) { Text($0).font(.mincho(small ? 36 : 43)).frame(height: small ? 43 : 52) }
            }
            .lineLimit(1).minimumScaleFactor(0.7).fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
            HStack(spacing: 0) { ForEach(0..<4, id: \.self) { seal($0, stage: stage, palette: palette) } }
                .frame(height: small ? 74 : 84)
                .padding(.vertical, 2)
                .overlay(alignment: .top) { Rectangle().frame(height: 2) }
                .overlay(alignment: .bottom) { Rectangle().frame(height: 2) }
                .padding(.top, 8)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("いま目覚めると、\(scenario.ending(rank: 3 - stage)?.stars ?? "")\(scenario.marks[stage])の結末")
            StrikeButton(game: game, scenario: scenario, palette: palette, height: small ? 78 : 88).padding(.top, small ? 10 : 12)
            if store.canSnooze {
                Button { Task { game.end(); await store.snooze() } } label: {
                    Ruby(text: scenario.snooze, ruby: "5分だけ寝る（あと\(WakeJudge.maxSnoozes - session.snoozes)回）", size: 18)
                        .frame(width: 240, height: 46).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.top, 4)
            }
        }
        .padding(.horizontal, 20)
    }

    /// One of the four seals. Each breaks when its time is up, and the ending behind it is gone.
    private func seal(_ i: Int, stage: Int, palette: Palette) -> some View {
        let now = i == stage, gone = i < stage
        let limit = i < 3 ? "\(Int(scenario.zones[i]))秒まで" : "寝坊"
        return VStack(spacing: 1) {
            Image(gone ? "icon_broken" : i == 3 ? "icon_\(scenario.id.rawValue)" : "icon_link").resizable().frame(width: 62, height: 26)
            Text("\(String(repeating: "★", count: 3 - i)) \(scenario.marks[i])".trimmingCharacters(in: .whitespaces)).font(.gothic(14))
            Text(gone ? "断たれた" : limit).font(.gothic(13, .bold))
        }
        .lineLimit(1).minimumScaleFactor(0.7)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(now ? palette.onMain : gone ? palette.faint : palette.ink)
        .background(now ? palette.main : .clear)
    }
}

/// The spoken line, one or two rows, sized to fill the width.
private struct Subtitle: View {
    let cue: Cue
    let ink: Color
    let halo: Color

    var body: some View {
        let rows = Self.rows("「\(cue.text)」")
        // The second row starts under the first letter, not under the bracket.
        let widest = rows.enumerated().map { $1.count + min($0, 1) }.max() ?? 1
        let size = min(rows.count == 1 ? 38 : 30, 360 / CGFloat(widest))
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { i, row in
                Outlined(text: row, size: size, fill: ink, line: halo, width: 10)
                    .frame(height: size * 1.25).padding(.leading, i == 0 ? 0 : size)
            }
        }
        .padding(.leading, -size * 0.45)  // the opening bracket hangs outside the margin
        .accessibilityElement()
        .accessibilityLabel("\(cue.who)、\(cue.text)")
    }

    /// Breaks a long line after the punctuation nearest its middle.
    static func rows(_ text: String) -> [String] {
        let c = Array(text)
        guard c.count > 14 else { return [text] }
        let breaks = c.indices.dropLast(2).filter { "、。！？ …".contains(c[$0]) && !"、。！？ …".contains(c[$0 + 1]) }
        let at = breaks.min { abs($0 - c.count / 2) < abs($1 - c.count / 2) } ?? c.count / 2
        return [String(c[...at]), String(c[(at + 1)...])].map { $0.trimmingCharacters(in: .whitespaces) }
    }
}

/// The big button. Two bars close in along its lower edge and meet in the middle on every beat.
private struct StrikeButton: View {
    @ObservedObject var game: MiniGame
    let scenario: Scenario
    let palette: Palette
    let height: CGFloat

    var body: some View {
        HStack(spacing: 16) {
            Ruby(text: scenario.strike, ruby: scenario.strikeHint, size: scenario.strike.count > 5 ? 34 : 38, rubySize: 14)
            Text(game.remaining).font(.gothic(17, .black)).monospacedDigit().fixedSize()
        }
        .frame(maxWidth: .infinity).frame(height: height)
        .background(palette.ink)
        .overlay(alignment: .bottom) {
            GeometryReader { geo in
                let part = game.kind == .seal ? game.progress : pow(game.phase, 1.6)
                HStack(spacing: 0) {
                    Rectangle().frame(width: geo.size.width / 2 * part)
                    Spacer(minLength: 0)
                    Rectangle().frame(width: geo.size.width / 2 * part)
                }
                .foregroundStyle(palette.main)
            }
            .frame(height: 9)
        }
        .foregroundStyle(palette.ground)
        .scaleEffect(game.judgementTick % 2 == 0 ? 1 : 0.985)
        .overlay(alignment: .topTrailing) {
            if let word = game.judgement {
                Outlined(text: word, size: 26, fill: palette.onMain, line: palette.main, width: 12)
                    .rotationEffect(.degrees(-6)).offset(x: 4, y: -20)
                    .id(game.judgementTick)
                    .transition(.asymmetric(insertion: .scale(scale: 1.7).combined(with: .opacity), removal: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.12).paced, value: game.judgementTick)
        .onTouchDown { _ in game.strike() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(scenario.strike)。\(scenario.strikeHint)")
        .accessibilityValue(game.remaining)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { game.strike() }
    }
}

/// 「目覚めよ」 slashes across the screen, holds, and leaves.
private struct CutIn: View {
    let call: RingingView.Call
    let palette: Palette
    let width: CGFloat
    let done: () -> Void
    @State private var open = false
    @State private var word = false
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        ZStack {
            Rectangle().fill(Ink.black)
                .overlay(Rectangle().fill(palette.main).padding(.vertical, 12))
                .frame(width: width * 1.3, height: call.last ? 300 : 176)
                .scaleEffect(y: open ? 1 : 0)
            Outlined(text: call.text, size: call.last ? 190 : 96, fill: Ink.bone, line: Ink.black, width: call.last ? 24 : 16, maxWidth: width - 36)
                .scaleEffect(word || still ? 1 : call.last ? 2.4 : 1)
                .offset(x: word || still || call.last ? 0 : width)
                .opacity(word ? 1 : 0)
        }
        .rotationEffect(.degrees(-7))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task {
            withAnimation(.easeOut(duration: 0.14).paced) { open = true }
            withAnimation(.spring(duration: 0.28, bounce: 0.3).delay(0.08).paced) { word = true }
            guard !call.last else { return }  // the last one stays until the ending takes over
            try? await Task.sleep(for: .seconds(1.25 * Pace.slow))
            withAnimation(.easeIn(duration: 0.16).paced) { open = false; word = false }
            try? await Task.sleep(for: .seconds(0.2 * Pace.slow))
            done()
        }
    }
}
