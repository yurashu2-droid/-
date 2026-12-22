import SwiftUI
import UIKit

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
                        NumeralWheel(range: 0..<24, selection: $draft.hour, ink: palette.onMain, label: "時") { "\($0)" }.frame(width: 150)
                        Text(":").font(.clock(92)).offset(y: -6).opacity(0.75)  // the system dims its rows this much
                        NumeralWheel(range: 0..<60, selection: $draft.minute, ink: palette.onMain, label: "分") { String(format: "%02d", $0) }.frame(width: 150)
                    }
                    .foregroundStyle(palette.onMain)
                    .frame(maxWidth: .infinity).frame(height: 280)
                    .background(palette.main)
                    .clipped()
                    .overlay(Rectangle().strokeBorder(palette.ink, lineWidth: 2).allowsHitTesting(false))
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

/// A column of blackletter numerals. The system picker does the turning; only its rows are ours.
struct NumeralWheel: UIViewRepresentable {
    let range: Range<Int>
    @Binding var selection: Int
    let ink: Color
    let label: String
    let format: (Int) -> String

    static let row: CGFloat = 96

    func makeUIView(context: Context) -> Picker {
        let picker = Picker()
        picker.dataSource = context.coordinator
        picker.delegate = context.coordinator
        picker.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        picker.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        return picker
    }

    func updateUIView(_ picker: Picker, context: Context) {
        context.coordinator.wheel = self
        let row = selection - range.lowerBound
        if picker.selectedRow(inComponent: 0) != row { picker.selectRow(row, inComponent: 0, animated: false) }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    /// Without the grey band the system draws over the chosen row.
    final class Picker: UIPickerView {
        override func layoutSubviews() {
            super.layoutSubviews()
            subviews.dropFirst().forEach { $0.isHidden = true }
        }
    }

    final class Coordinator: NSObject, UIPickerViewDataSource, UIPickerViewDelegate {
        var wheel: NumeralWheel
        init(_ wheel: NumeralWheel) { self.wheel = wheel }

        func numberOfComponents(in pickerView: UIPickerView) -> Int { 1 }
        func pickerView(_ pickerView: UIPickerView, numberOfRowsInComponent component: Int) -> Int { wheel.range.count }
        func pickerView(_ pickerView: UIPickerView, rowHeightForComponent component: Int) -> CGFloat { NumeralWheel.row }
        func pickerView(_ pickerView: UIPickerView, didSelectRow row: Int, inComponent component: Int) {
            wheel.selection = wheel.range.lowerBound + row
        }
        func pickerView(_ pickerView: UIPickerView, viewForRow row: Int, forComponent component: Int, reusing view: UIView?) -> UIView {
            let label = view as? UILabel ?? UILabel()
            label.font = UIFont(name: Font.clockName, size: 108) ?? .systemFont(ofSize: 90, weight: .black)
            label.textAlignment = .center
            label.textColor = UIColor(wheel.ink)
            label.text = wheel.format(wheel.range.lowerBound + row)
            label.accessibilityLabel = "\(wheel.range.lowerBound + row)\(wheel.label)"
            return label
        }
    }
}
