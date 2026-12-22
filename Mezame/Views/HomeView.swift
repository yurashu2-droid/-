import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var store: AppStore
    @State private var showSettings = false

    var body: some View {
        ZStack(alignment: .top) {
            Theme.night.ignoresSafeArea()
            StarField().frame(height: 300).ignoresSafeArea(edges: .top)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    alarmBlock.padding(.top, 36)
                    HorizonLine().padding(.top, 26)
                    scenarioBlock.padding(.top, 28)
                    Spacer(minLength: 32)
                    collectionRow
                    Button { store.testNow() } label: {
                        Label("いま鳴らして試す", systemImage: "bell")
                    }
                    .buttonStyle(GoldButtonStyle(filled: false))
                    .padding(.top, 10)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
                .frame(minHeight: 720, alignment: .top)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showSettings) { SettingsSheet().environmentObject(store) }
    }

    private var header: some View {
        HStack {
            Text("MEZAME").font(Theme.latin(20)).tracking(6.4)
            Spacer()
            Button { store.path.append(.collection) } label: {
                Image(systemName: "book.pages").font(.system(size: 19, weight: .light)).frame(width: 44, height: 44)
            }.accessibilityLabel("目覚めの記録")
            Button { showSettings = true } label: {
                Image(systemName: "gearshape").font(.system(size: 19, weight: .light)).frame(width: 44, height: 44)
            }.accessibilityLabel("設定")
        }
        .frame(height: 44)
    }

    private var alarmBlock: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                SectionLabel(text: "今夜の目覚め")
                Spacer()
                Toggle("アラーム", isOn: Binding(get: { store.plan.enabled },
                                              set: { on in Task { await store.setEnabled(on) } }))
                    .labelsHidden().tint(Theme.gold).disabled(store.busy)
            }
            Button { store.path.append(.setup) } label: {
                Text(store.plan.timeLabel)
                    .font(Theme.numerals(104))
                    .monospacedDigit()
                    .foregroundStyle(store.plan.enabled ? Theme.ink : Theme.faint)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
            }
            .accessibilityLabel("目覚める時刻 \(store.plan.timeLabel)。変更する")
            TimelineView(.everyMinute) { ctx in
                Text("\(store.nextFireLabel(now: ctx.date))・\(store.plan.repeatLabel)")
                    .font(.system(size: 14)).foregroundStyle(Theme.muted)
            }
            .padding(.top, 10)
        }
    }

    @ViewBuilder private var scenarioBlock: some View {
        if let scenario = store.current {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    SectionLabel(text: "目覚めの物語")
                    Spacer()
                    Button("変える") { store.path.append(.select) }
                        .font(.system(size: 14, weight: .medium)).foregroundStyle(Theme.gold)
                        .frame(minHeight: 44)
                }
                Button { store.path.append(.select) } label: {
                    ScenarioCard(scenario: scenario, collection: store.collection, compact: false)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var collectionRow: some View {
        Button { store.path.append(.collection) } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("目覚めの記録").font(.system(size: 13)).foregroundStyle(Theme.muted)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text("\(store.collection.total)").font(Theme.mincho(20))
                        Text("/ \(store.book?.totalEndings ?? 12) の結末").font(.system(size: 14, weight: .medium)).foregroundStyle(Theme.muted)
                    }
                }
                Spacer()
                VStack(spacing: 5) {
                    ForEach(store.scenarios) { sc in
                        let found = Double(store.collection.found(in: sc)) / Double(max(1, sc.endings.count))
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Theme.line)
                                Capsule().fill(ScenarioTheme.of(sc.id).isLight ? Color(hex: 0x8FA1E0) : ScenarioTheme.of(sc.id).accent)
                                    .frame(width: geo.size.width * found)
                            }
                        }
                        .frame(width: 92, height: 3)
                    }
                }
                Image(systemName: "chevron.right").font(.system(size: 13)).foregroundStyle(Theme.muted).padding(.leading, 12)
            }
            .padding(.vertical, 16).padding(.horizontal, 4)
            .overlay(alignment: .top) { Rectangle().fill(Theme.line).frame(height: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// A scenario's card in its own palette. Used on Home and the selection list.
struct ScenarioCard: View {
    let scenario: Scenario
    let collection: EndingCollection
    var compact: Bool
    var selected: Bool = false
    /// Shown instead of the check mark while the story is not bought yet.
    var price: String?

    var body: some View {
        let t = ScenarioTheme.of(scenario.id)
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(scenario.latin).font(Theme.latin(12)).tracking(2.2).foregroundStyle(t.accent)
                Spacer()
                if let price {
                    Label(price, systemImage: "lock.fill").font(.system(size: 12, weight: .bold)).foregroundStyle(t.accent)
                        .padding(.horizontal, 10).frame(height: 24).background(Capsule().fill(t.card))
                        .overlay(Capsule().stroke(t.accent))
                } else if selected {
                    Image(systemName: "checkmark").font(.system(size: 12, weight: .heavy)).foregroundStyle(t.onAccent)
                        .frame(width: 24, height: 24).background(Circle().fill(t.accent))
                }
            }
            Text(scenario.title).font(Theme.mincho(compact ? 22 : 25)).padding(.top, compact ? 4 : 6)
            Text(compact ? scenario.pitch : scenario.tagline)
                .font(.system(size: compact ? 13 : 14)).lineSpacing(compact ? 5 : 6).foregroundStyle(t.sub)
                .padding(.top, compact ? 6 : 8)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                if compact {
                    Text("声：\(scenario.cast)").font(.system(size: 12)).foregroundStyle(t.sub)
                } else {
                    EndingPips(scenario: scenario, collection: collection)
                }
                Spacer()
                Text("結末 \(collection.found(in: scenario)) / \(scenario.endings.count)")
                    .font(.system(size: compact ? 12 : 13)).foregroundStyle(t.sub)
            }
            .padding(.top, compact ? 14 : 18)
        }
        .foregroundStyle(t.ink)
        .padding(compact ? 20 : 22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(alignment: .topTrailing) {
            ScenarioEmblem(id: scenario.id, color: t.deep)
                .frame(width: compact ? 150 : 180, height: compact ? 150 : 180)
                .opacity(t.isLight ? 0.6 : 0.5)
                .offset(x: compact ? 40 : 46, y: compact ? -36 : -40)
        }
        .background(t.card)
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(selected ? t.accent : t.cardLine, lineWidth: selected ? 1.5 : 1))
        .accessibilityElement(children: .combine)
    }
}

struct SelectView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var picked: ScenarioID?

    var body: some View {
        let chosen = picked ?? store.plan.scenario
        VStack(alignment: .leading, spacing: 0) {
            BackButton().frame(height: 44)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("今夜は、どう目覚める？").font(Theme.mincho(28))
                    Text("止めた瞬間で、その朝の結末が決まります。")
                        .font(.system(size: 14)).foregroundStyle(Theme.muted).padding(.top, 8)
                    VStack(spacing: 14) {
                        ForEach(store.scenarios) { sc in
                            Button { picked = sc.id } label: {
                                ScenarioCard(scenario: sc, collection: store.collection, compact: true, selected: chosen == sc.id,
                                             price: lockedPrice(sc.id))
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(chosen == sc.id ? .isSelected : [])
                        }
                    }
                    .padding(.top, 24)
                }
                .padding(.horizontal, 4)
                .padding(.bottom, 16)
            }
            Button { store.preview(chosen) } label: { Label("ためしに鳴らす", systemImage: "play") }
                .buttonStyle(GoldButtonStyle(filled: false))
                .disabled(store.busy)
                .padding(.bottom, 10)
            Button(actionLabel(chosen)) {
                Task {
                    if isLocked(chosen) {
                        guard await store.buy(chosen) else { return }
                    }
                    if chosen != store.plan.scenario { await store.choose(chosen) }
                    dismiss()
                }
            }
            .buttonStyle(GoldButtonStyle())
            .disabled(store.busy)
            .padding(.bottom, 8)
        }
        .padding(.horizontal, 20)
        .background(Theme.night.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .task { await store.stories.loadProducts() }
    }

    private func isLocked(_ id: ScenarioID) -> Bool {
        !store.stories.access.canSave(id, replacing: store.plan.scenario)
    }

    private func lockedPrice(_ id: ScenarioID) -> String? {
        isLocked(id) ? (store.stories.price(of: id) ?? "有料") : nil
    }

    private func actionLabel(_ id: ScenarioID) -> String {
        guard isLocked(id) else { return "この目覚めにする" }
        return store.stories.price(of: id).map { "\($0) で買って使う" } ?? "買って使う"
    }
}
