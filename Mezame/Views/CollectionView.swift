import SwiftUI

struct CollectionView: View {
    @EnvironmentObject private var store: AppStore
    @State private var tab: ScenarioID?

    var body: some View {
        let current = tab ?? store.plan.scenario
        VStack(alignment: .leading, spacing: 0) {
            BackButton().frame(height: 44)
            HStack(alignment: .lastTextBaseline) {
                Text("目覚めの記録").font(Theme.mincho(28))
                Spacer()
                HStack(alignment: .lastTextBaseline, spacing: 2) {
                    Text("\(store.collection.total)").font(Theme.numerals(28)).foregroundStyle(Theme.gold)
                    Text(" / \(store.book?.totalEndings ?? 12)").font(Theme.numerals(18)).foregroundStyle(Theme.muted)
                }
            }
            .padding(.horizontal, 4).padding(.top, 4)

            HStack(spacing: 6) {
                ForEach(store.scenarios) { sc in
                    let t = ScenarioTheme.of(sc.id)
                    let on = sc.id == current
                    Button { withAnimation(.easeOut(duration: 0.2)) { tab = sc.id } } label: {
                        Text(shortName(sc.id)).font(.system(size: 13, weight: .bold))
                            .frame(maxWidth: .infinity, minHeight: 40)
                            .foregroundStyle(on ? t.onAccent : Theme.muted)
                            .background(Capsule().fill(on ? t.accent : .clear))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .padding(4)
            .background(Capsule().fill(Theme.surface))
            .padding(.top, 18)

            Text("早く目覚めるほど、手に入りにくい結末に出会えます。")
                .font(.system(size: 13)).foregroundStyle(Theme.muted).padding(.top, 16).padding(.horizontal, 4)

            if let sc = store.scenario(current) {
                ScrollView {
                    VStack(spacing: 10) {
                        ForEach(sc.endings.sorted { $0.rank > $1.rank }) { e in
                            if let record = store.collection.records[e.id] {
                                FoundEndingRow(ending: e, theme: .of(sc.id), record: record)
                            } else {
                                LockedEndingRow(ending: e)
                            }
                        }
                    }
                    .padding(.top, 12)
                    .padding(.bottom, 24)
                }
            }
        }
        .padding(.horizontal, 20)
        .background(Theme.night.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }

    private func shortName(_ id: ScenarioID) -> String {
        switch id {
        case .dark: return "闇落ち"
        case .isekai: return "異世界転生"
        case .hero: return "英雄"
        }
    }
}

struct FoundEndingRow: View {
    let ending: Ending
    let theme: ScenarioTheme
    let record: EndingRecord

    var body: some View {
        HStack(spacing: 14) {
            Text(ending.kanji).font(Theme.mincho(20)).foregroundStyle(theme.accent)
                .frame(width: 48, height: 64)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(theme.accent))
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Text(ending.title).font(Theme.mincho(17))
                    Spacer()
                    Text(ending.stars).font(.system(size: 12)).tracking(1.2).foregroundStyle(theme.accent)
                }
                Text("「\(ending.quote)」").font(.system(size: 13)).foregroundStyle(theme.sub).lineLimit(1)
                Text(Self.when(record)).font(.system(size: 11)).foregroundStyle(theme.sub).padding(.top, 2)
            }
        }
        .foregroundStyle(theme.ink)
        .padding(.horizontal, 16).padding(.vertical, 14)
        .background(theme.card, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(theme.cardLine))
        .accessibilityElement(children: .combine)
    }

    static func when(_ r: EndingRecord) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ja_JP")
        f.dateFormat = "M月d日 H:mm"
        let times = r.count > 1 ? "・\(r.count)回" : ""
        return "\(f.string(from: r.firstAt)) に出会った・最速 \(Int(r.bestElapsed))秒\(times)"
    }
}

struct LockedEndingRow: View {
    let ending: Ending

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "lock").font(.system(size: 16, weight: .light)).foregroundStyle(Theme.faint)
                .frame(width: 48, height: 64)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 8))
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Text("？？？").font(Theme.mincho(17)).foregroundStyle(Color(hex: 0x8A90A8))
                    Spacer()
                    Text(ending.stars).font(.system(size: 12)).tracking(1.2).foregroundStyle(Color(hex: 0x8A90A8))
                }
                Text(ending.hint).font(.system(size: 13)).foregroundStyle(Theme.muted)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 14)
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color(hex: 0x2E3756), style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("未発見の結末。\(ending.hint)")
    }
}

struct SettingsSheet: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var permission = "確認中…"
    @State private var confirmReset = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LabeledContent("鳴らし方", value: store.alarms.modeLabel)
                    LabeledContent("許可", value: permission)
                    Text(store.alarms.limitation).font(.footnote).foregroundStyle(Theme.muted)
                } header: { Text("アラーム") }

                Section {
                    Button("10秒後にシステムのアラームを鳴らす") { Task { await store.testSystemAlarm(); dismiss() } }
                    Button("いますぐアプリ内で鳴らす") { dismiss(); store.testNow() }
                    Toggle("テストの結末も記録に入れる", isOn: $store.settings.recordTests).tint(Theme.gold)
                } header: { Text("テスト") } footer: {
                    Text("ふだんは、本当の朝に目覚めたときだけ記録されます。")
                }

                Section {
                    Button("購入を復元") { Task { dismiss(); await store.restorePurchases() } }.disabled(store.busy)
                } header: { Text("物語") } footer: {
                    Text("一度買った物語は、同じApple Accountのほかの端末でも使えます。")
                }

                Section {
                    Text("MEZAMEは、アカウントや個人情報を集めません。アラームの時刻と目覚めの記録は、このiPhoneの中だけに保存されます。購入の手続きはAppleが行います。")
                        .font(.footnote).foregroundStyle(Theme.muted)
                } header: { Text("プライバシー") }

                Section {
                    Button("記録をすべて消す", role: .destructive) { confirmReset = true }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.night)
            .navigationTitle("設定")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("閉じる") { dismiss() } } }
            .confirmationDialog("集めた結末をすべて消しますか？", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("消す", role: .destructive) { store.resetCollection() }
            }
            .task { permission = await store.alarms.authorizationSummary() }
        }
        .presentationDetents([.medium, .large])
        .preferredColorScheme(.dark)
    }
}
