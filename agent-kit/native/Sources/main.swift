import UIKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        // G14: DGWindow records the last touch for DGTouchPointer (the original FDGTouch::Last).
        let w = DGWindow(frame: UIScreen.main.bounds)
        w.backgroundColor = .black
        w.rootViewController = StageVC()
        w.makeKeyAndVisible()
        window = w
        PlatformLifecycle.shared.start()
        // The live-viewer control server is a simulator test bridge only; a device build has no
        // local viewer and should not open a listening socket. All DG_* hooks still work on device.
        #if targetEnvironment(simulator)
        DGControlServer.shared.start()
        #endif
        return true
    }

    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        .landscape
    }
}
