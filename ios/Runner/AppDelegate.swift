import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let lightMeter = LightMeter()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let messenger = engineBridge.applicationRegistrar.messenger()
    FlutterEventChannel(name: "hinata/light", binaryMessenger: messenger)
      .setStreamHandler(lightMeter)
    FlutterMethodChannel(name: "hinata/system", binaryMessenger: messenger)
      .setMethodCallHandler(handleSystemCall)
    #if MEASUREMENT_TOOLS
      FlutterMethodChannel(name: "hinata/measurements", binaryMessenger: messenger)
        .setMethodCallHandler(MeasurementLog.handle)
    #endif
  }

  private func handleSystemCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "requestCameraAccess":
      LightMeter.requestAccess { result($0) }
    case "openSettings":
      if let url = URL(string: UIApplication.openSettingsURLString) {
        UIApplication.shared.open(url)
      }
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}
