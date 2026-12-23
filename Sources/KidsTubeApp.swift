import SwiftUI
import UIKit

final class AppOrientationDelegate: NSObject, UIApplicationDelegate {
    static var defaultUnlockedMask: UIInterfaceOrientationMask {
        UIDevice.current.userInterfaceIdiom == .pad ? .all : .allButUpsideDown
    }
    static var orientationLock: UIInterfaceOrientationMask = UIDevice.current.userInterfaceIdiom == .pad ? .all : .allButUpsideDown

    func application(
        _ application: UIApplication,
        supportedInterfaceOrientationsFor window: UIWindow?
    ) -> UIInterfaceOrientationMask {
        return Self.orientationLock
    }

    @MainActor
    static func applyOrientation(_ mask: UIInterfaceOrientationMask) {
        orientationLock = mask
        if #available(iOS 16.0, *) {
            let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            for scene in scenes {
                for window in scene.windows {
                    window.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
                    window.rootViewController?.presentedViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
                }
                let prefs = UIWindowScene.GeometryPreferences.iOS(interfaceOrientations: mask)
                scene.requestGeometryUpdate(prefs) { _ in }
            }
        } else {
            let value: Int
            if mask == .landscapeRight || mask == .landscape {
                value = UIInterfaceOrientation.landscapeRight.rawValue
            } else if mask == .portrait {
                value = UIInterfaceOrientation.portrait.rawValue
            } else {
                value = UIInterfaceOrientation.unknown.rawValue
            }
            if value != UIInterfaceOrientation.unknown.rawValue {
                UIDevice.current.setValue(value, forKey: "orientation")
            }
            UIViewController.attemptRotationToDeviceOrientation()
        }
    }
}

@main
struct BapBoTVApp: App {
    @UIApplicationDelegateAdaptor(AppOrientationDelegate.self) private var appDelegate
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
                        store.refreshDailyCountersIfNeeded(force: true)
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
