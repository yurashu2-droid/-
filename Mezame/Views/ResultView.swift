import SwiftUI

struct ResultView: View {
    @EnvironmentObject private var store: AppStore
    let result: WakeResult
    @State private var shareImage: Image?
    @State private var revealed = false

    private var palette: Palette { .of(result.ending, in: result.scenario.id) }

    var body: some View {
        GeometryReader { geo in
            let safe = geo.safeAreaInsets
            let height = geo.size.height + safe.top + safe.bottom, bottom = max(safe.bottom, 16)
            VStack(spacing: 0) {
                Color.clear
                    .frame(height: height - 318 - bottom)
                    .overlay(alignment: .bottom) { EndingArt(id: result.ending.id, revealed: revealed, room: height - 318 - bottom).frame(width: geo.size.width) }
                    .clipped()
                    .overlay(alignment: .top) { tags.padding(.top, max(safe.top, 16) + 6) }
                details.frame(height: 318, alignment: .top).padding(.bottom, bottom)
            }
            .ignoresSafeArea()
        }
        .foregroundStyle(palette.ink)
        .background { ZStack { palette.ground; Self.artTop(result, palette).frame(maxHeight: .infinity, alignment: .top) }.ignoresSafeArea() }
        .preferredColorScheme(.dark)
        .onAppear {
            withAnimation(.spring(duration: 0.4, bounce: 0.35).delay(0.25).paced) { revealed = true }
            shareImage = Self.render(result)
        }
        .sensoryFeedback(.impact(weight: .heavy), trigger: revealed) { _, _ in store.settings.haptics }
    }

    /// Tall phones show a strip above the picture; it carries the picture's own background colour.
    private static func artTop(_ result: WakeResult, _ palette: Palette) -> some View {
        (result.ending.rank == 0 ? Ink.bone : palette.main).frame(height: 300)
    }

    private var tags: some View {
        HStack {
            Tag(text: result.scenario.title, fill: Ink.black, ink: Ink.bone, size: 15)
            Spacer()
            if result.recorded {
                Tag(text: result.ending.rank == 0 ? "寝坊" : result.isNew ? "新しい結末" : "再びの結末",
                    fill: result.ending.rank == 0 ? palette.main : Ink.bone, ink: result.ending.rank == 0 ? palette.onMain : Ink.black, size: 15)
            } else {
                Tag(text: "おためし（記録なし）", fill: Ink.bone, ink: Ink.black, size: 15)
            }
        }
        .padding(.horizontal, 20)
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 0) {
            EndingWords(result: result, palette: palette)
            HStack(spacing: 10) {
                if let shareImage {
                    ShareLink(item: shareImage, preview: SharePreview("\(result.ending.title)｜MEZAME", image: shareImage)) {
                        Ruby(text: "世に知らしめる", ruby: "共有する", size: 25, rubySize: 14)
                    }
                    .buttonStyle(Slab(fill: palette.main, ink: palette.onMain, height: 72))
                }
                Button { store.closeRing() } label: { Ruby(text: "去る", ruby: "とじる", size: 22, rubySize: 14) }
                    .buttonStyle(Slab(fill: palette.ground, ink: palette.ink, border: palette.ink, height: 72))
                    .frame(maxWidth: shareImage == nil ? .infinity : 100)
            }
            .padding(.top, 20)
        }
        .padding(.horizontal, 20)
    }

    static func clock(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "H:mm:ss"
        return f.string(from: date)
    }

    @MainActor private static func render(_ result: WakeResult) -> Image? {
        let renderer = ImageRenderer(content: ShareCard(result: result))
        renderer.scale = 1080 / 390
        return renderer.uiImage.map { Image(uiImage: $0) }
    }
}

/// Name, line, time and today's title of an ending. Shared by the screen and the shared picture.
private struct EndingWords: View {
    let result: WakeResult
    let palette: Palette

    var body: some View {
        let e = result.ending
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Text(e.title).font(.mincho(e.title.count > 5 ? 42 : 50)).minimumScaleFactor(0.6)
                Spacer(minLength: 0)
                Text(e.rank == 0 ? "" : e.stars).font(.gothic(24)).fixedSize()
                    .accessibilityLabel("星\(e.rank)つ")
            }
            .frame(height: 66)
            Outlined(text: "「\(e.quote)」", size: 20, fill: palette.ink, line: .clear, width: 0, maxWidth: 344).frame(height: 28).padding(.leading, -9)
            Text("\(ResultView.clock(result.wokeAt))に\(result.scenario.awake)。鳴ってから\(Int(result.elapsed))秒。\(result.score.label)")
                .font(.gothic(15, .bold)).monospacedDigit().minimumScaleFactor(0.7).frame(height: 28)
            HStack(spacing: 12) {
                Tag(text: "今日の二つ名", fill: palette.main, ink: palette.onMain)
                Text(e.alias).font(.mincho(23)).minimumScaleFactor(0.6)
                Spacer(minLength: 0)
            }
            .frame(height: 54)
            .overlay(alignment: .top) { Rectangle().frame(height: 2) }
            .overlay(alignment: .bottom) { Rectangle().frame(height: 2) }
            .padding(.top, 10)
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }
}

/// What gets shared: a 9:16 poster of the ending, ready for a story post.
struct ShareCard: View {
    let result: WakeResult

    var body: some View {
        let palette = Palette.of(result.ending, in: result.scenario.id)
        VStack(spacing: 0) {
            Color.clear.frame(height: 470)
                .overlay(alignment: .bottom) { EndingArt(id: result.ending.id).frame(width: 390) }
                .clipped()
                .overlay(alignment: .top) {
                    HStack {
                        Tag(text: result.scenario.title, fill: Ink.black, ink: Ink.bone, size: 15)
                        Spacer()
                        Text("MEZAME").font(.clock(30)).padding(.horizontal, 10).foregroundStyle(Ink.bone).background(Ink.black)
                    }
                    .padding(20)
                }
            EndingWords(result: result, palette: palette).padding(.horizontal, 20)
            Spacer(minLength: 0)
        }
        .foregroundStyle(palette.ink)
        .frame(width: 390, height: 390.0 * 16 / 9)
        .background(palette.ground)
    }
}
