import SwiftUI

@main
struct KidsTubeApp: App {
    @StateObject private var store = KidsTubeStore()

    var body: some Scene {
        WindowGroup {
            KidsTubeRootView(store: store)
        }
    }
}
