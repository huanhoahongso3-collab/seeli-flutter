import Flutter
import UIKit

/// Native <-> Flutter bridge for hybrid mode on iOS.
/// Existing screens stay in SwiftUI (`SeeliApp`); new features are launched in Flutter via `openFlutterFeature`.
@MainActor
final class SeeliFlutterBridge {
  static let shared = SeeliFlutterBridge()
  static let channelName = "com.tunnaduong.seeli/bridge"

  private var engine: FlutterEngine?

  private init() {}

  func openFlutterFeature(
    feature: String,
    token: String? = nil,
    language: String? = nil
  ) {
    guard
      let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
      let root = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController
    else { return }

    let eng = engine ?? {
      let e = FlutterEngine(name: "seeli_hybrid_engine")
      e.run(withEntrypoint: "hybridMain", initialRoute: "feature:\(feature)")
      GeneratedPluginRegistrant.register(with: e)
      engine = e
      return e
    }()

    let vc = FlutterViewController(engine: eng, nibName: nil, bundle: nil)
    let bridge = FlutterMethodChannel(
      name: Self.channelName,
      binaryMessenger: eng.binaryMessenger
    )
    bridge.setMethodCallHandler { [weak vc] call, result in
      if call.method == "closeFeature" {
        DispatchQueue.main.async { vc?.dismiss(animated: true) }
        result(nil)
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
    bridge.invokeMethod("openFeature", arguments: [
      "feature": feature,
      "token": token as Any,
      "language": language as Any,
    ])
    root.present(vc, animated: true)
  }
}
