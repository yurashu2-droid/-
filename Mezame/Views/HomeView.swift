import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var store: AppStore
    @State private var showSettings = false

    private var story: ScenarioID { store.plan.scenario }
    private var palette: Palette { .of(story) }

    var body: some View {
        GeometryReader { geo in
            let safe = geo.safeAreaInsets
            let height = geo.size.height + safe.top + safe.bottom
            ScrollView {
                VStack(spacing: 0) {
                    sky(size: CGSize(width: geo.size.width, height: max(318, height - 372 - max(safe.bottom, 14))), top: safe.top)
                    panel.padding(.bottom, max(safe.bottom, 14))
                }
                .animation(.easeOut(duration: 0.3), value: story)
            }
            .scrollBounceBehavior(.basedOnSize)
            .ignoresSafeArea()
        }
        .background(palette.ground.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showSettings) { SettingsSheet().environmentObject(store) }
        .task { await store.stories.loadProducts() }
    }

    // MARK: the alarm, in the story's colour

    private func sky(size: CGSize, top: CGFloat) -> some View {
        let u = size.width / 390, on = store.plan.enabled, small = size.height < 400
        return ZStack {
            palette.main
            MagicCircle(story: story, size: 512 * u).position(x: size.width / 2, y: size.height * 0.567)
                .mask { StatusFade(height: top) }
            Image("emblem_\(story.rawValue)").resizable().frame(width: size.width, height: 400 * u)
                .position(x: size.width / 2, y: size.height * 0.53)
                .accessibilityHidden(true)
            Button { store.path.append(.setup) } label: {
                Outlined(text: store.plan.timeLabel, font: Font.clockName, size: 196 * u, fill: on ? Ink.bone : palette.main,
                         line: Ink.black, width: 14 * u, maxWidth: size.width - 44, tight: true)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("目覚める時刻 \(store.plan.timeLabel)。変更する")
            .position(x: size.width / 2, y: size.height * (small ? 0.525 : 0.555))
        }
        .frame(width: size.width, height: size.height)
        .overlay(alignment: .top) { chips.padding(.top, max(top, 20) + 4).padding(.horizontal, 20) }
        .overlay(alignment: .bottom) { vow.padding(.bottom, small ? 12 : 26) }
        .clipped()
    }

    private var chips: some View {
        let on = store.plan.enabled
        return HStack(alignment: .top) {
            Ruby(text: "覚醒の刻", ruby: "アラーム", size: 24)
                .padding(.horizontal, 12).frame(height: 60).background(Ink.black)
            Spacer()
            Button { Task { await store.setEnabled(!on) } } label: {
                HStack(spacing: 6) {
                    Image(on ? "icon_eye" : "icon_eye_closed").resizable().frame(width: 40, height: 17)
                    Text(on ? "開眼（ON）" : "閉眼（OFF）").font(.gothic(15))
                }
                .padding(.horizontal, 12).frame(height: 60).background(Ink.black)
            }
            .buttonStyle(.plain)
            .disabled(store.busy)
            .accessibilityLabel("アラーム").accessibilityValue(on ? "オン" : "オフ").accessibilityAddTraits(.isToggle)
        }
        .foregroundStyle(Ink.bone)
    }

    private var vow: some View {
        Button { store.path.append(.setup) } label: {
            VStack(spacing: 6) {
                Text(store.plan.enabled ? store.current?.dawn ?? "" : "今は、眠りについている").font(.mincho(20)).lineLimit(1)
                TimelineView(.everyMinute) { ctx in
                    Text(store.countdownLabel(now: ctx.date)).font(.gothic(15)).underline()
                }
            }
            .padding(.vertical, 11).frame(width: 280).background(Ink.black).foregroundStyle(Ink.bone)
        }
        .buttonStyle(.plain)
    }

    // MARK: the stories

    private var panel: some View {
        VStack(spacing: 0) {
            HStack(alignment: .bottom, spacing: 4) {
                Ruby(text: "契約の書", ruby: "物語をえらぶ", size: 20).accessibilityAddTraits(.isHeader)
                Spacer()
                Button { store.path.append(.collection) } label: {
                    Text("集めた結末 \(store.collection.total) / \(store.book?.totalEndings ?? 12)").font(.gothic(15)).underline()
                        .frame(height: 44, alignment: .bottom).contentShape(Rectangle())
                }
                Button { showSettings = true } label: {
                    Image(systemName: "gearshape.fill").font(.system(size: 19)).frame(width: 44, height: 44, alignment: .bottomTrailing)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("設定")
            }
            .buttonStyle(.plain)
            .frame(height: 54, alignment: .bottom)
            VStack(spacing: 8) { ForEach(store.scenarios) { row($0) } }
                .padding(.top, 12)
            Button { store.testNow() } label: { Ruby(text: store.current?.dare ?? "", ruby: "ためしに鳴らす", size: 25, rubySize: 14) }
                .buttonStyle(Slab(fill: palette.main, ink: palette.onMain))
                .padding(.top, 18)
        }
        .padding(.horizontal, 20)
        .foregroundStyle(palette.ink)
        .background(palette.ground)
    }

    private func row(_ s: Scenario) -> some View {
        let selected = s.id == story, usable = store.stories.access.canSave(s.id, replacing: story)
        return Button {
            if !usable { store.path.append(.story(s.id)) } else if !selected { Task { await store.choose(s.id) } }
        } label: {
            HStack {
                Ruby(text: s.title, ruby: s.ruby, size: 23, alignment: .leading).layoutPriority(1)
                Spacer(minLength: 8)
                if selected {
                    Tag(text: "契約中", fill: palette.main, ink: palette.onMain)
                } else if usable {
                    Rectangle().fill(Palette.of(s.id).main).frame(width: 14, height: 14).rotationEffect(.degrees(45)).padding(.trailing, 6)
                    Text("\(store.collection.found(in: s))/\(s.endings.count)").font(.gothic(15, .bold))
                } else {
                    Image("icon_lock").resizable().frame(width: 47, height: 20).padding(.trailing, -8)
                    Text(store.stories.price(of: s.id) ?? "有料").font(.gothic(15))
                }
            }
            .padding(.horizontal, 14)
            .frame(height: 62)
            .foregroundStyle(selected ? palette.ground : palette.ink)
            .background(selected ? palette.ink : palette.ground)
            .overlay(Rectangle().strokeBorder(palette.ink, lineWidth: 2))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(store.busy)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// A story that has not been bought yet: what it is, a free try, and the price.
struct StoryView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    let id: ScenarioID

    var body: some View {
        let palette = Palette.of(id)
        GeometryReader { geo in
            let safe = geo.safeAreaInsets
            if let s = store.scenario(id) {
                VStack(spacing: 0) {
                    palette.main
                    .overlay { Color.clear.overlay { MagicCircle(story: id, size: 512 * geo.size.width / 390) }.mask { StatusFade(height: safe.top) } }
                    .overlay {
                        VStack(spacing: 14) {
                            Tag(text: "この物語の声", fill: Ink.black, ink: Ink.bone, size: 15)
                            Outlined(text: "「\(s.calls[1])」", size: 46, fill: Ink.bone, line: Ink.black, width: 13, maxWidth: geo.size.width - 30)
                        }
                        .padding(.top, safe.top)
                    }
                    .overlay(alignment: .topLeading) {
                        Button { dismiss() } label: {
                            Image(systemName: "chevron.left").font(.system(size: 20, weight: .black)).foregroundStyle(Ink.bone)
                                .frame(width: 48, height: 48).background(Ink.black)
                        }
                        .accessibilityLabel("戻る")
                        .padding(.leading, 20).padding(.top, max(safe.top, 20) + 4)
                    }
                    .clipped()
                    details(s, palette).fixedSize(horizontal: false, vertical: true).padding(.bottom, max(safe.bottom, 14))
                }
                .ignoresSafeArea()
            }
        }
        .background(palette.ground.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .task { await store.stories.loadProducts() }
    }

    private func details(_ s: Scenario, _ palette: Palette) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Ruby(text: s.title, ruby: s.ruby, size: 40, alignment: .leading)
            Text(s.pitch).font(.gothic(16, .bold)).lineSpacing(5).fixedSize(horizontal: false, vertical: true).padding(.top, 8)
            HStack(spacing: 8) {
                ForEach(0..<4, id: \.self) { i in
                    VStack(spacing: 4) {
                        Image(i == 3 ? "icon_\(id.rawValue)" : "icon_link").resizable().frame(width: 52, height: 22)
                        Text("？").font(.mincho(26))
                    }
                    .frame(maxWidth: .infinity).frame(height: 78)
                    .overlay(Rectangle().strokeBorder(palette.ink, lineWidth: 2))
                }
            }
            .padding(.top, 18)
            .accessibilityHidden(true)
            Text("結末は4つ。早く目覚めるほど、いい結末になる。\n声：\(s.cast)").font(.gothic(14, .bold)).lineSpacing(4)
                .foregroundStyle(palette.faint).padding(.top, 10)
            Button {
                Task {
                    guard await store.buy(id) else { return }
                    await store.choose(id)
                    dismiss()
                }
            } label: {
                Ruby(text: "契約する", ruby: store.stories.price(of: id).map { "\($0)で買って使う" } ?? "買って使う", size: 26, rubySize: 14)
            }
            .buttonStyle(Slab(fill: palette.main, ink: palette.onMain, height: 72))
            .padding(.top, 18)
            Button { store.preview(id) } label: { Ruby(text: s.dare, ruby: "無料でためしに鳴らす", size: 22) }
                .buttonStyle(Slab(fill: palette.ground, ink: palette.ink, border: palette.ink, height: 62))
                .padding(.top, 10)
        }
        .disabled(store.busy)
        .padding(.horizontal, 20).padding(.top, 18)
        .foregroundStyle(palette.ink)
        .background(palette.ground)
    }
}
