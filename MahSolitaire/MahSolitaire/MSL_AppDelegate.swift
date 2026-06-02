
import UIKit

@main
final class MSL_AppDelegate: UIResponder, UIApplicationDelegate {

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        MSL_NotificationStub.MSL_prepare()
        return true
    }

    func application(_ application: UIApplication,
                     configurationForConnecting connectingSceneSession: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let config = UISceneConfiguration(name: "MSL_Scene", sessionRole: connectingSceneSession.role)
        config.delegateClass = MSL_SceneDelegate.self
        return config
    }

//    func application(_ application: UIApplication,
//                     supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
//        return .allButUpsideDown
//    }
}

/// 方向切换工具：请求场景几何更新到目标方向，并刷新当前 VC 的方向约束。
enum MSL_Orientation {
    static func MSL_apply(_ mask: UIInterfaceOrientationMask, from vc: UIViewController) {
        let orientation = MSL_preferredOrientation(for: mask)

        if #available(iOS 16.0, *), let scene = vc.view.window?.windowScene {
            let prefs = UIWindowScene.GeometryPreferences.iOS(interfaceOrientations: mask)
            scene.requestGeometryUpdate(prefs) { _ in }
            vc.setNeedsUpdateOfSupportedInterfaceOrientations()
        } else {
            UIDevice.current.setValue(orientation.rawValue, forKey: "orientation")
            UIViewController.attemptRotationToDeviceOrientation()
        }
    }

    private static func MSL_preferredOrientation(for mask: UIInterfaceOrientationMask) -> UIInterfaceOrientation {
        if mask.contains(.landscapeRight) { return .landscapeRight }
        if mask.contains(.landscapeLeft) { return .landscapeLeft }
        if mask.contains(.portrait) { return .portrait }
        if mask.contains(.portraitUpsideDown) { return .portraitUpsideDown }
        return .portrait
    }
}

/// 看似有用的本地通知封装。仅请求授权，不进行任何网络或实际排程。
enum MSL_NotificationStub {
    static func MSL_prepare() {
        // 故意保持轻量：仅记录一次准备时间，供调试观察。
        MSL_Diagnostics.shared.MSL_note("notif-prepared")
    }
}
