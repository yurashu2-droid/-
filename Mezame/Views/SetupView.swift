import SwiftUI

struct SetupView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var draft = AlarmPlan()
    @State private var loaded = false

    private let dayOrder = [2, 3, 4, 5, 6, 7, 1]
    private let dayLabels = [1: "日", 2: "月", 3: "火", 4: "水", 5: "木", 6: "金", 7: "土"]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("キャンセル") { dismiss() }.foregroundStyle(Theme.muted).frame(minHeight: 44)
                Spacer()
                Text("目覚める時刻").font(.system(size: 16, weight: .bold))
                Spacer()
                Button("保存") {
                    Task {
                        var plan = draft
                        plan.enabled = true
                        if await store.save(plan) { dismiss() }
                    }
                }
                .font(.system(size: 16, weight: .bold)).foregroundStyle(Theme.gold).frame(minHeight: 44)
                .disabled(store.busy)
            }
            .padding(.horizontal, 4)

            ScrollView {
                VStack(spacing: 0) {
                    ZStack {
                        VStack(spacing: 0) {
                            Rectangle().fill(Theme.gold.opacity(0.45)).frame(height: 1)
                            Spacer().frame(height: 58)
                            Rectangle().fill(Theme.gold.opacity(0.45)).frame(height: 1)
                        }
                        .padding(.horizontal, 12)
                        HStack(spacing: 18) {
                            NumeralWheel(range: 0..<24, selection: $draft.hour, format: { "\($0)" })
                            Text(":").font(Theme.numerals(60)).foregroundStyle(Theme.gold).offset(y: -4)
                            NumeralWheel(range: 0..<60, selection: $draft.minute, format: { String(format: "%02d", $0) })
                        }
                    }
                    .frame(height: 240)
                    .padding(.top, 24)

                    VStack(alignment: .leading, spacing: 12) {
                        SectionLabel(text: "くり返す日").padding(.horizontal, 4)
                        HStack(spacing: 6) {
                            ForEach(dayOrder, id: \.self) { day in
                                let on = draft.weekdays.contains(day)
                                Button {
                                    if on { draft.weekdays.removeAll { $0 == day } } else { draft.weekdays.append(day) }
                                } label: {
                                    Text(dayLabels[day] ?? "").font(.system(size: 15, weight: .medium))
                                        .frame(maxWidth: .infinity, minHeight: 46)
                                        .foregroundStyle(on ? Theme.onGold : Theme.muted)
                                        .background(Capsule().fill(on ? Theme.gold : .clear))
                                        .overlay(Capsule().stroke(on ? Theme.gold : Theme.line2))
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("\(dayLabels[day] ?? "")曜日")
                                .accessibilityAddTraits(on ? .isSelected : [])
                            }
                        }
                        Text(draft.weekdays.isEmpty ? "曜日を選ばないと、1回だけ鳴ります。" : draft.repeatLabel)
                            .font(.system(size: 12)).foregroundStyle(Theme.muted).padding(.horizontal, 4)
                    }
                    .padding(.top, 30)

                    VStack(spacing: 0) {
                        Button { store.path.append(.select) } label: {
                            HStack {
                                Text("目覚めの物語").font(.system(size: 15))
                                Spacer()
                                Text(store.current?.title ?? "")
                                    .font(.system(size: 15))
                                    .foregroundStyle(ScenarioTheme.of(store.plan.scenario).isLight ? Color(hex: 0x8FA1E0) : ScenarioTheme.of(store.plan.scenario).accent)
                                Image(systemName: "chevron.right").font(.system(size: 12)).foregroundStyle(Theme.muted)
                            }
                            .padding(.horizontal, 18).frame(minHeight: 54).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        Divider().overlay(Theme.line)
                        HStack {
                            Text("スヌーズ").font(.system(size: 15))
                            Spacer()
                            Text("5分ごと・\(WakeJudge.maxSnoozes)回まで").font(.system(size: 15)).foregroundStyle(Theme.muted)
                        }
                        .padding(.horizontal, 18).frame(minHeight: 54)
                        Divider().overlay(Theme.line)
                        Toggle(isOn: $store.settings.haptics) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("ミニゲームの振動").font(.system(size: 15))
                                Text("叩いた手応えを指に返します").font(.system(size: 12)).foregroundStyle(Theme.muted)
                            }
                        }
                        .tint(Theme.gold)
                        .padding(.horizontal, 18).padding(.vertical, 10)
                    }
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: 18))
                    .padding(.top, 28)

                    Text("念のため、慣れるまでは標準の時計アプリにも\n予備のアラームを入れておいてください。")
                        .font(.system(size: 12)).lineSpacing(5).foregroundStyle(Theme.muted)
                        .multilineTextAlignment(.center).padding(.top, 28)
                }
                .padding(.bottom, 24)
            }
        }
        .padding(.horizontal, 20)
        .background(Theme.night.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            if !loaded { draft = store.plan; loaded = true }
            draft.scenario = store.plan.scenario
        }
    }
}

/// A snapping column of large serif numerals, like the design's time wheel.
struct NumeralWheel: View {
    let range: Range<Int>
    @Binding var selection: Int
    let format: (Int) -> String
    @State private var scrolled: Int?

    private let row: CGFloat = 48

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            LazyVStack(spacing: 0) {
                ForEach(range, id: \.self) { value in
                    Text(format(value))
                        .font(Theme.numerals(62))
                        .monospacedDigit()
                        .frame(height: row)
                        .frame(maxWidth: .infinity)
                        .scrollTransition(.interactive, axis: .vertical) { view, phase in
                            view.scaleEffect(1 - min(0.55, abs(phase.value) * 0.32))
                                .opacity(1 - min(0.8, abs(phase.value) * 0.45))
                        }
                        .id(value)
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.vertical, row * 2, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        .scrollPosition(id: $scrolled, anchor: .center)
        .frame(width: 110, height: row * 5)
        .mask(LinearGradient(colors: [.clear, .black, .black, .clear], startPoint: .top, endPoint: .bottom))
        .onAppear { scrolled = selection }
        .onChange(of: scrolled) { _, value in if let value { selection = value } }
        .sensoryFeedback(.selection, trigger: scrolled)
        .accessibilityElement()
        .accessibilityLabel(format(selection))
        .accessibilityAdjustableAction { dir in
            switch dir {
            case .increment: selection = min(range.upperBound - 1, selection + 1)
            case .decrement: selection = max(range.lowerBound, selection - 1)
            @unknown default: break
            }
            scrolled = selection
        }
    }
}
