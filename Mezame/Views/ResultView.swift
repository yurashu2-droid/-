import SwiftUI

struct ResultView: View {
    @EnvironmentObject private var store: AppStore
    let result: WakeResult
    @State private var shareImage: Image?
    @State private var revealed = false

    private var theme: ScenarioTheme { .of(result.scenario.id) }

    var body: some View {
        VStack(spacing: 0) {
            Text(result.isNew ? "新しい結末" : "また会えた結末")
                .font(.system(size: 13)).tracking(2).foregroundStyle(theme.sub)
            Text("おはよう。").font(Theme.mincho(26)).padding(.top, 6)

            EndingCard(scenario: result.scenario, ending: result.ending, isNew: result.isNew)
                .frame(width: 272, height: 404)
                .padding(.top, 24)
                .scaleEffect(revealed ? 1 : 0.92)
                .opacity(revealed ? 1 : 0)
                .rotation3DEffect(.degrees(revealed ? 0 : 14), axis: (x: 1, y: 0, z: 0))

            HStack(spacing: 16) {
                Text("\(Self.clock(result.wokeAt)) に目覚めた")
                Text("鳴ってから \(Int(result.elapsed))秒")
                Text(result.score.label).foregroundStyle(theme.isLight ? Color(hex: 0x8A6D2A) : Theme.gold)
            }
            .font(.system(size: 13)).foregroundStyle(theme.sub).monospacedDigit()
            .padding(.top, 20)

            HStack(spacing: 10) {
                EndingPips(scenario: result.scenario, collection: store.collection, width: 24)
                Text("\(shortTitle) \(store.collection.found(in: result.scenario)) / \(result.scenario.endings.count)")
                    .font(.system(size: 13)).foregroundStyle(theme.sub)
            }
            .padding(.top, 12)

            if !result.recorded {
                Text("テストのため、記録には入りません").font(.system(size: 12)).foregroundStyle(theme.sub).padding(.top, 10)
            }

            Spacer(minLength: 16)

            HStack(spacing: 10) {
                if let shareImage {
                    ShareLink(item: shareImage, preview: SharePreview(result.ending.title, image: shareImage)) {
                        Label("カードを共有", systemImage: "square.and.arrow.up")
                            .font(.system(size: 15)).frame(maxWidth: .infinity, minHeight: 54)
                            .foregroundStyle(theme.ink)
                            .overlay(Capsule().stroke(theme.cardLine))
                    }
                }
                Button {
                    store.closeRing(showCollection: result.recorded)
                } label: {
                    Text(result.recorded ? "記録を見る" : "閉じる").font(.system(size: 15, weight: .bold))
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .foregroundStyle(Theme.onGold)
                        .background(Capsule().fill(Theme.gold))
                }
            }
        }
        .foregroundStyle(theme.ink)
        .padding(.horizontal, 24)
        .padding(.top, 40)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.ground.ignoresSafeArea())
        .preferredColorScheme(theme.isLight ? .light : .dark)
        .onAppear {
            withAnimation(.spring(duration: 0.8, bounce: 0.25).delay(0.15)) { revealed = true }
            renderShareImage()
        }
    }

    private var shortTitle: String {
        switch result.scenario.id {
        case .dark: return "闇落ち"
        case .isekai: return "異世界転生"
        case .hero: return "英雄"
        }
    }

    static func clock(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "H:mm:ss"
        return f.string(from: date)
    }

    @MainActor private func renderShareImage() {
        let card = ShareCard(result: result)
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3
        if let ui = renderer.uiImage { shareImage = Image(uiImage: ui) }
    }
}

/// The collectible card: one kanji, its rarity, title and the line that ended the morning.
struct EndingCard: View {
    let scenario: Scenario
    let ending: Ending
    var isNew: Bool

    var body: some View {
        let t = ScenarioTheme.of(scenario.id)
        VStack(spacing: 0) {
            HStack {
                Text("\(scenario.latin)・0\(4 - ending.rank)").font(Theme.latin(11)).tracking(2).foregroundStyle(t.accent)
                Spacer()
                if isNew {
                    Text("NEW").font(.system(size: 11, weight: .bold)).tracking(1)
                        .foregroundStyle(Theme.onGold)
                        .padding(.horizontal, 8).padding(.vertical, 2)
                        .background(Capsule().fill(Theme.gold))
                }
            }
            Text(ending.kanji).font(Theme.mincho(76)).padding(.top, 46)
            Text(ending.stars).font(.system(size: 15)).tracking(4.5)
                .foregroundStyle(t.isLight ? Color(hex: 0x9A7B33) : Theme.gold).padding(.top, 30)
            Text(ending.title).font(Theme.mincho(24)).padding(.top, 8)
                .minimumScaleFactor(0.8).lineLimit(1)
            Spacer(minLength: 8)
            Text("「\(ending.quote)」").font(Theme.mincho(14, bold: false)).lineSpacing(6)
                .multilineTextAlignment(.center).foregroundStyle(t.sub)
        }
        .foregroundStyle(t.ink)
        .padding(.horizontal, 22).padding(.top, 26).padding(.bottom, 22)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(alignment: .top) {
            ScenarioEmblem(id: scenario.id, color: t.deep).frame(width: 272, height: 272).opacity(0.55).padding(.top, 18)
        }
        .background(t.card)
        .clipShape(RoundedRectangle(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(t.deep, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}

/// What gets shared: the card plus the wake time, framed for a vertical post.
struct ShareCard: View {
    let result: WakeResult

    var body: some View {
        let t = ScenarioTheme.of(result.scenario.id)
        VStack(spacing: 18) {
            Text("MEZAME").font(Theme.latin(14)).tracking(5).foregroundStyle(t.sub)
            EndingCard(scenario: result.scenario, ending: result.ending, isNew: false).frame(width: 272, height: 404)
            Text("\(ResultView.clock(result.wokeAt)) に目覚めた・鳴ってから\(Int(result.elapsed))秒")
                .font(.system(size: 13)).foregroundStyle(t.sub)
        }
        .padding(28)
        .background(t.ground)
        .environment(\.colorScheme, t.isLight ? .light : .dark)
    }
}
