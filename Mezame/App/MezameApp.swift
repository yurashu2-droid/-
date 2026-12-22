import SwiftUI

@main
struct MezameApp: App {
    @StateObject private var store = AppStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .preferredColorScheme(.dark)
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

    var body: some View {
        ZStack {
            Theme.night.ignoresSafeArea()
            if store.book == nil {
                ContentUnavailableView("物語を読み込めません", systemImage: "book.closed",
                                       description: Text("scenarios.json がアプリに含まれているか確認してください。"))
            } else {
                NavigationStack(path: $store.path) {
                    HomeView()
                        .navigationDestination(for: Route.self) { route in
                            switch route {
                            case .select: SelectView()
                            case .setup: SetupView()
                            case .collection: CollectionView()
                            }
                        }
                }
            }
        }
        .foregroundStyle(Theme.ink)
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
            Circle().fill(Theme.gold).frame(width: 6, height: 6)
            Text(text).font(.system(size: 14)).frame(maxWidth: .infinity, alignment: .leading)
            Button(action: close) { Image(systemName: "xmark").font(.system(size: 13)).frame(width: 32, height: 32) }
                .accessibilityLabel("お知らせを閉じる")
        }
        .padding(.leading, 16).padding(.trailing, 6).padding(.vertical, 8)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Theme.gold.opacity(0.35)))
        .padding(.horizontal, 16)
        .foregroundStyle(Theme.ink)
    }
}
