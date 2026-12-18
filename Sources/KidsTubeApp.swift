import SwiftUI

@main
struct BapBoTVApp: App {
    @StateObject private var store = KidsTubeStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            KidsTubeRootView(store: store)
                .onAppear {
                    store.setAppActive(true)
                    store.performAutoRefreshIfNeeded(force: false)
                }
                .onChange(of: scenePhase) { phase in
                    switch phase {
                    case .active:
                        store.setAppActive(true)
                        store.refreshDailyCountersIfNeeded()
                        store.evaluateScreenTimeLock()
                        store.performAutoRefreshIfNeeded(force: false)
                    case .inactive, .background:
                        store.setAppActive(false)
                    @unknown default:
                        break
                    }
                }
        }
    }
}
