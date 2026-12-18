import SwiftUI

@main
struct KidsTubeApp: App {
    @StateObject private var store = KidsTubeStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            KidsTubeRootView(store: store)
                .onAppear {
                    store.performAutoRefreshIfNeeded(force: false)
                }
                .onChange(of: scenePhase) { phase in
                    if phase == .active {
                        store.refreshDailyCountersIfNeeded()
                        store.evaluateScreenTimeLock()
                        store.performAutoRefreshIfNeeded(force: false)
                    }
                }
        }
    }
}
