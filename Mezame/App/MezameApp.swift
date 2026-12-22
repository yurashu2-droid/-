import SwiftUI

@main
struct MezameApp: App {
    @StateObject private var store = AppStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .dynamicTypeSize(.medium ... .xLarge)  // screens are laid out like posters
                .task {
                    #if DEBUG
                    if Demo.active { return await Demo.run(store) }
                    #endif
                    await store.start()
                }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active { store.becameActive() }
                }
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var store: AppStore

    /// Whether the front screen needs a dark clock and battery. Decided once here: screens in a
    /// navigation stack that each ask for their own colour scheme overrule one another.
    private var darkClock: Bool {
        switch store.path.last {
        case .story(let id): Palette.of(id).darkStatus
        case .setup: Palette.of(store.plan.scenario).isLight
        case .collection: Palette.of(store.bookTab ?? store.plan.scenario).isLight
        case nil: Palette.of(store.plan.scenario).darkStatus
        }
    }

    var body: some View {
        let palette = Palette.of(store.plan.scenario)
        ZStack {
            palette.ground.ignoresSafeArea()
            if store.book == nil {
                ContentUnavailableView("物語を読み込めません", systemImage: "book.closed",
                                       description: Text("scenarios.json がアプリに含まれているか確認してください。"))
            } else {
                NavigationStack(path: $store.path) {
                    HomeView()
                        .navigationDestination(for: Route.self) { route in
                            switch route {
                            case .story(let id): StoryView(id: id)
                            case .setup: SetupView()
                            case .collection: CollectionView()
                            }
                        }
                }
            }
        }
        .foregroundStyle(palette.ink)
        .preferredColorScheme(darkClock ? .light : .dark)
        .fullScreenCover(item: $store.ring) { session in
            RingFlowView(session: session).environmentObject(store)
        }
        .alert("確認してください", isPresented: Binding(get: { store.errorMessage != nil },
                                                    set: { if !$0 { store.errorMessage = nil } })) {
            Button("閉じる", role: .cancel) { store.errorMessage = nil }
        } message: { Text(store.errorMessage ?? "") }
        .overlay(alignment: .top) {
            if let notice = store.notice, store.ring == nil {
                NoticeBanner(text: notice) { store.notice = nil }
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .task(id: notice) {
                        try? await Task.sleep(for: .seconds(4))
                        if store.notice == notice { withAnimation { store.notice = nil } }
                    }
            }
        }
        .animation(.easeOut(duration: 0.25), value: store.notice)
        #if DEBUG
        .overlay { DemoCover() }
        #endif
    }
}

struct NoticeBanner: View {
    let text: String
    let close: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Text(text).font(.gothic(15, .bold)).frame(maxWidth: .infinity, alignment: .leading)
            Button(action: close) { Image(systemName: "xmark").font(.system(size: 14, weight: .black)).frame(width: 44, height: 44) }
                .accessibilityLabel("お知らせを閉じる")
        }
        .padding(.leading, 16).padding(.trailing, 6).padding(.vertical, 8)
        .background(Ink.black)
        .overlay(Rectangle().strokeBorder(Ink.bone, lineWidth: 2))
        .padding(.horizontal, 16)
        .foregroundStyle(Ink.bone)
    }
}
