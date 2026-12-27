import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let lightMeter = LightMeter()
  private let voiceDeck = VoiceDeck()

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
    FlutterMethodChannel(name: "hinata/sky", binaryMessenger: messenger)
      .setMethodCallHandler(handleSkyCall)
    FlutterMethodChannel(name: "hinata/voice", binaryMessenger: messenger)
      .setMethodCallHandler(voiceDeck.handle)
    FlutterEventChannel(name: "hinata/voice-events", binaryMessenger: messenger)
      .setStreamHandler(voiceDeck)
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
    case "folders":
      do {
        result(try Self.folders())
      } catch {
        result(FlutterError(code: "folders", message: error.localizedDescription, details: nil))
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func handleSkyCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "capture", let path = call.arguments as? String else {
      result(FlutterMethodNotImplemented)
      return
    }
    lightMeter.captureSky(to: path) { result($0) }
  }

  /// 記録と下書きの置き場所。
  private static func folders() throws -> [String: String] {
    let files = FileManager.default
    var entries = try files.url(
      for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
    ).appendingPathComponent("entries", isDirectory: true)
    try files.createDirectory(at: entries, withIntermediateDirectories: true)
    // 声と写真を端末の外へ出さないため、iCloudのバックアップにも含めない。
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try entries.setResourceValues(values)

    let drafts = files.temporaryDirectory.appendingPathComponent("drafts", isDirectory: true)
    return ["entries": entries.path, "drafts": drafts.path]
  }
}
