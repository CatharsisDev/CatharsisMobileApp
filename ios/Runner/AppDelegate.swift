import Flutter
import UIKit

// UIScene lifecycle (required from Xcode 27 / iOS 27 SDK).
//
// Apps built with Xcode 27 that still use the old app-delegate-only lifecycle
// crash on launch. With scenes, the window belongs to the scene, not the
// AppDelegate, and the Flutter engine is created after
// didFinishLaunchingWithOptions — so plugin registration and method channels
// live in didInitializeImplicitFlutterEngine instead.
// See https://docs.flutter.dev/release/breaking-changes/uiscenedelegate
//
// The scene manifest in Info.plist points at SceneDelegate (below).

/// Signature theme background. Used so window corners never flash white
/// before Flutter paints its first frame.
private let signatureBackground = UIColor(
  red: 250.0/255.0, green: 241.0/255.0, blue: 225.0/255.0, alpha: 1.0)

/// Current window background. Updated by Dart whenever the theme changes.
private var currentWindowBackground = signatureBackground

/// Applies [currentWindowBackground] to the app's main window only — the one
/// hosting the FlutterViewController.
///
/// It must NOT touch the other windows UIKit creates in the same scene (the
/// keyboard / text-effects window, alert windows, sign-in sheets). Those sit
/// on top of the app and are normally transparent; giving them an opaque
/// colour covers the whole screen. That's exactly what happened after Google
/// sign-in (typing in the web form creates the keyboard window): the screen
/// turned solid beige/white and the app looked frozen.
private func applyWindowBackground() {
  for scene in UIApplication.shared.connectedScenes {
    guard let windowScene = scene as? UIWindowScene else { continue }
    for window in windowScene.windows where window.rootViewController is FlutterViewController {
      window.backgroundColor = currentWindowBackground
    }
  }
}

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Don't touch window / rootViewController here — with scenes they don't
    // exist yet. Everything engine-related happens in the callback below.
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    // Method channel so Dart can update the window background whenever the
    // user changes theme (keeps corners in sync with the app background).
    // Called from lib/provider/theme_provider.dart.
    let channel = FlutterMethodChannel(
      name: "app/window_color",
      binaryMessenger: engineBridge.applicationRegistrar.messenger())

    channel.setMethodCallHandler { call, result in
      guard call.method == "setWindowColor",
            let argb = call.arguments as? Int else {
        result(FlutterMethodNotImplemented)
        return
      }
      let a = CGFloat((argb >> 24) & 0xFF) / 255.0
      let r = CGFloat((argb >> 16) & 0xFF) / 255.0
      let g = CGFloat((argb >>  8) & 0xFF) / 255.0
      let b = CGFloat( argb        & 0xFF) / 255.0
      DispatchQueue.main.async {
        currentWindowBackground = UIColor(red: r, green: g, blue: b, alpha: a)
        applyWindowBackground()
      }
      result(nil)
    }
  }
}

/// Scene delegate. Subclasses FlutterSceneDelegate so Flutter and plugins
/// (Google Sign-In, notifications, etc.) still receive scene callbacks —
/// always call super in overrides.
///
/// Kept in this file so no Xcode project changes are needed. Referenced in
/// Info.plist as $(PRODUCT_MODULE_NAME).SceneDelegate.
class SceneDelegate: FlutterSceneDelegate {
  override func sceneDidBecomeActive(_ scene: UIScene) {
    super.sceneDidBecomeActive(scene)
    // Re-apply the theme background whenever the window becomes active
    // (first launch and every return from the background).
    applyWindowBackground()
  }
}
