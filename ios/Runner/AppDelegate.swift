import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  private var secureField: UITextField?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)

    if let controller = window?.rootViewController as? FlutterViewController {
      let channel = FlutterMethodChannel(
        name: "com.tunnaduong.seeli/security",
        binaryMessenger: controller.binaryMessenger
      )
      channel.setMethodCallHandler { [weak self] call, result in
        if call.method == "setSecure" {
          let args = call.arguments as? [String: Any]
          let enabled = args?["enabled"] as? Bool ?? false
          DispatchQueue.main.async {
            self?.setSecureScreen(enabled)
          }
          result(nil)
        } else {
          result(FlutterMethodNotImplemented)
        }
      }
      let bridgeChannel = FlutterMethodChannel(
        name: "com.tunnaduong.seeli/bridge",
        binaryMessenger: controller.binaryMessenger
      )
      bridgeChannel.setMethodCallHandler { [weak controller] call, result in
        if call.method == "closeFeature" {
          DispatchQueue.main.async {
            controller?.dismiss(animated: true)
          }
          result(nil)
        } else {
          result(FlutterMethodNotImplemented)
        }
      }
    }

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  /// Launches a Flutter feature screen from native iOS code using the `hybridMain` entrypoint.
  func openFlutterFeature(
    from presenter: UIViewController,
    feature: String,
    token: String? = nil,
    language: String? = nil
  ) {
    let engine = FlutterEngine(name: "seeli_hybrid_engine")
    engine.run(withEntrypoint: "hybridMain", initialRoute: "feature:\(feature)")
    GeneratedPluginRegistrant.register(with: engine)

    let vc = FlutterViewController(engine: engine, nibName: nil, bundle: nil)
    let bridge = FlutterMethodChannel(
      name: "com.tunnaduong.seeli/bridge",
      binaryMessenger: engine.binaryMessenger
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
    presenter.present(vc, animated: true)
  }

  private func setSecureScreen(_ enabled: Bool) {
    guard let window = self.window else { return }
    if secureField == nil && enabled {
      let field = UITextField()
      field.translatesAutoresizingMaskIntoConstraints = false
      field.isUserInteractionEnabled = false
      field.isSecureTextEntry = true
      window.addSubview(field)
      field.centerYAnchor.constraint(equalTo: window.centerYAnchor).isActive = true
      field.centerXAnchor.constraint(equalTo: window.centerXAnchor).isActive = true
      window.layer.superlayer?.addSublayer(field.layer)
      field.layer.sublayers?.first?.addSublayer(window.layer)
      secureField = field
    }
    secureField?.isSecureTextEntry = enabled
  }
}
