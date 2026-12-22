import SwiftUI

struct CollectionView: View {
    @EnvironmentObject private var store: AppStore
    @State private var tab: ScenarioID?

    var body: some View {
        let current = tab ?? store.plan.scenario, palette = Palette.of(current)
        VStack(spacing: 0) {
            TopBar(title: "結末の書", ruby: "集めた結末") {
                HStack(alignment: .lastTextBaseline, spacing: 4) {
                    Text("\(store.collection.total)").font(.clock(48))
                    Text("/ \(store.book?.totalEndings ?? 12)").font(.clock(28))
                }
                .accessibilityElement()
                .accessibilityLabel("\(store.book?.totalEndings ?? 12)のうち\(store.collection.total)")
            }
            HStack(spacing: 0) {
                ForEach(store.scenarios) { s in
                    let on = s.id == current, colour = Palette.of(s.id)
                    Button { withAnimation(.easeOut(duration: 0.2)) { tab = s.id } } label: {
                        VStack(spacing: 0) {
                            Text(s.short).font(.mincho(21))
                            Text("\(store.collection.found(in: s))/\(s.endings.count)").font(.gothic(13))
                        }
                        .frame(maxWidth: .infinity).frame(height: 58)
                        .foregroundStyle(on ? colour.onMain : palette.ink)
                        .background(on ? colour.main : .clear)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .overlay(Rectangle().strokeBorder(palette.ink, lineWidth: 2))
            .padding(.top, 10)
            if let s = store.scenario(current) {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 16) {
                        ForEach(s.endings.sorted { $0.rank > $1.rank }) { EndingCell(ending: $0, story: s, record: store.collection.records[$0.id]) }
                    }
                    .padding(.vertical, 16)
                }
                .scrollIndicators(.hidden)
            }
        }
        .padding(.horizontal, 20)
        .foregroundStyle(palette.ink)
        .background(palette.ground.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .preferredColorScheme(palette.isLight ? .light : .dark)
    }
}

/// An ending's picture once it has been met; before that, the hint on how to meet it.
private struct EndingCell: View {
    let ending: Ending
    let story: Scenario
    let record: EndingRecord?

    var body: some View {
        let palette = Palette.of(story.id)
        VStack(alignment: .leading, spacing: 3) {
            Group {
                if record != nil {
                    Color.clear.overlay(alignment: .bottom) { EndingArt(id: ending.id) }.clipped()
                } else {
                    VStack(spacing: 10) {
                        Image("icon_lock").resizable().frame(width: 94, height: 40)
                        Text(ending.hint).font(.gothic(14, .bold)).multilineTextAlignment(.center).lineSpacing(3)
                    }
                    .padding(14).frame(maxWidth: .infinity, maxHeight: .infinity)
                    .foregroundStyle(palette.faint)
                }
            }
            .frame(height: 206)
            .overlay(Rectangle().strokeBorder(record == nil ? palette.faint : palette.ink, style: StrokeStyle(lineWidth: 2, dash: record == nil ? [6, 5] : [])))
            HStack(spacing: 4) {
                Text(record == nil ? "？？？" : ending.title).font(.mincho(18)).minimumScaleFactor(0.6)
                Spacer(minLength: 0)
                Text(ending.rank == 0 ? "寝坊" : ending.stars).font(.gothic(13)).fixedSize()
            }
            .padding(.top, 4)
            Text(record.map(Self.detail) ?? "まだ目覚めていない").font(.gothic(13, .bold)).foregroundStyle(palette.faint).minimumScaleFactor(0.8)
        }
        .lineLimit(record == nil ? 3 : 1)
        .accessibilityElement(children: .combine)
    }

    static func detail(_ r: EndingRecord) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ja_JP")
        f.dateFormat = "M/d"
        return "\(f.string(from: r.firstAt))・最速\(Int(r.bestElapsed))秒" + (r.count > 1 ? "・\(r.count)回" : "")
    }
}

struct SettingsSheet: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var permission = "確認中…"
    @State private var confirmReset = false

    var body: some View {
        let accent = Palette.of(store.plan.scenario)
        NavigationStack {
            List {
                Group {
                    Section {
                        LabeledContent("鳴らし方", value: store.alarms.modeLabel)
                        LabeledContent("許可", value: permission)
                        Text(store.alarms.limitation).font(.footnote).foregroundStyle(.secondary)
                    } header: { Text("アラーム") }

                    Section {
                        Button("10秒後にシステムのアラームを鳴らす") { Task { await store.testSystemAlarm(); dismiss() } }
                        Button("いますぐアプリ内で鳴らす") { dismiss(); store.testNow() }
                        Toggle("テストの結末も記録に入れる", isOn: $store.settings.recordTests).tint(accent.main)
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
                            .font(.footnote).foregroundStyle(.secondary)
                    } header: { Text("プライバシー") }

                    Section {
                        Text("書体はShippori Mincho B1とGrenze Gotischを使っています（SIL Open Font License 1.1）。")
                            .font(.footnote).foregroundStyle(.secondary)
                        if let license = Bundle.main.url(forResource: "OFL", withExtension: "txt").flatMap({ try? String(contentsOf: $0, encoding: .utf8) }) {
                            NavigationLink("書体のライセンス") {
                                ScrollView { Text(license).font(.footnote).padding(20) }.background(Ink.black).navigationTitle("書体のライセンス")
                            }
                        }
                    } header: { Text("権利表記") }

                    Section {
                        Button("記録をすべて消す", role: .destructive) { confirmReset = true }
                    }
                }
                .listRowBackground(Color(hex: 0x1D1B26))
            }
            .foregroundStyle(Ink.bone)
            .scrollContentBackground(.hidden)
            .background(Ink.black)
            .navigationTitle("設定")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("閉じる") { dismiss() }.tint(Ink.bone) } }
            .confirmationDialog("集めた結末をすべて消しますか？", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("消す", role: .destructive) { store.resetCollection() }
            }
            .task { permission = await store.alarms.authorizationSummary() }
        }
        .presentationDetents([.medium, .large])
        .preferredColorScheme(.dark)
    }
}
