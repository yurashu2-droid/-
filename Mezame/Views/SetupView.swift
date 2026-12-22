import SwiftUI

struct SetupView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var draft = AlarmPlan()
    @State private var loaded = false

    private let dayOrder = [2, 3, 4, 5, 6, 7, 1]
    private let dayLabels = [1: "日", 2: "月", 3: "火", 4: "水", 5: "木", 6: "金", 7: "土"]

    var body: some View {
        let palette = Palette.of(store.plan.scenario)
        VStack(spacing: 0) {
            TopBar(title: "覚醒の刻", ruby: "目覚める時刻") { EmptyView() }
            ScrollView {
                VStack(spacing: 0) {
                    HStack(spacing: 4) {
                        NumeralWheel(range: 0..<24, selection: $draft.hour, format: { "\($0)" })
                        Text(":").font(.clock(92)).offset(y: -6)
                        NumeralWheel(range: 0..<60, selection: $draft.minute, format: { String(format: "%02d", $0) })
                    }
                    .foregroundStyle(palette.onMain)
                    .frame(maxWidth: .infinity).frame(height: 280)
                    .background(palette.main)
                    .overlay(Rectangle().strokeBorder(palette.ink, lineWidth: 2))
                    .padding(.top, 12)

                    VStack(alignment: .leading, spacing: 10) {
                        Ruby(text: "契約の日", ruby: "くり返す曜日", size: 20, alignment: .leading)
                        HStack(spacing: 0) { ForEach(dayOrder, id: \.self) { dayButton($0, palette) } }
                            .overlay(Rectangle().strokeBorder(palette.ink, lineWidth: 2))
                        Text(draft.weekdays.isEmpty ? "曜日を選ばないと、1回だけ鳴ります。" : draft.repeatLabel)
                            .font(.gothic(14, .bold)).foregroundStyle(palette.faint)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 24)

                    VStack(spacing: 0) {
                        HStack {
                            Text("スヌーズ")
                            Spacer()
                            Text("5分ごと・\(WakeJudge.maxSnoozes)回まで")
                        }
                        .frame(minHeight: 52)
                        Rectangle().frame(height: 2)
                        Toggle("叩いた手応えを振動で返す", isOn: $store.settings.haptics).tint(palette.main).frame(minHeight: 52)
                    }
                    .font(.gothic(15, .bold))
                    .overlay(alignment: .top) { Rectangle().frame(height: 2) }
                    .overlay(alignment: .bottom) { Rectangle().frame(height: 2) }
                    .padding(.top, 24)

                    Text("慣れるまでは、標準の時計アプリにも予備のアラームを入れておいてください。")
                        .font(.gothic(13, .bold)).lineSpacing(4).foregroundStyle(palette.faint)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 16)
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            Button {
                Task {
                    var plan = draft
                    plan.enabled = true
                    if await store.save(plan) { dismiss() }
                }
            } label: { Ruby(text: "この刻に目覚める", ruby: "保存する", size: 25, rubySize: 14) }
                .buttonStyle(Slab(fill: palette.main, ink: palette.onMain, height: 72))
                .disabled(store.busy)
                .padding(.bottom, 10)
        }
        .padding(.horizontal, 20)
        .foregroundStyle(palette.ink)
        .background(palette.ground.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .preferredColorScheme(palette.isLight ? .light : .dark)
        .onAppear {
            if !loaded { draft = store.plan; loaded = true }
        }
    }

    private func dayButton(_ day: Int, _ palette: Palette) -> some View {
        let on = draft.weekdays.contains(day)
        return Button {
            if on { draft.weekdays.removeAll { $0 == day } } else { draft.weekdays.append(day) }
        } label: {
            Text(dayLabels[day] ?? "").font(.mincho(22))
                .frame(maxWidth: .infinity).frame(height: 54)
                .foregroundStyle(on ? palette.ground : palette.faint)
                .background(on ? palette.ink : .clear)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(dayLabels[day] ?? "")曜日")
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// A snapping column of blackletter numerals.
struct NumeralWheel: View {
    let range: Range<Int>
    @Binding var selection: Int
    let format: (Int) -> String
    @State private var scrolled: Int?

    private let row: CGFloat = 92

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            LazyVStack(spacing: 0) {
                ForEach(range, id: \.self) { value in
                    Text(format(value))
                        .font(.clock(108))
                        .frame(height: row)
                        .frame(maxWidth: .infinity)
                        .scrollTransition(.interactive, axis: .vertical) { view, phase in
                            view.scaleEffect(1 - min(0.5, abs(phase.value) * 0.5))
                                .opacity(1 - min(0.75, abs(phase.value) * 0.7))
                        }
                        .id(value)
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.vertical, row, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        .scrollPosition(id: $scrolled, anchor: .center)
        .frame(width: 140, height: row * 3)
        .onAppear { scrolled = selection }
        .onChange(of: scrolled) { _, value in if let value { selection = value } }
        .onChange(of: selection) { _, value in if scrolled != value { scrolled = value } }
        .sensoryFeedback(.selection, trigger: scrolled)
        .accessibilityElement()
        .accessibilityLabel(format(selection))
        .accessibilityAdjustableAction { dir in
            switch dir {
            case .increment: selection = min(range.upperBound - 1, selection + 1)
            case .decrement: selection = max(range.lowerBound, selection - 1)
            @unknown default: break
            }
        }
    }
}
