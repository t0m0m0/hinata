#if MEASUREMENT_TOOLS
  import Flutter
  import UIKit

  /// 計測値を端末内のCSVに残し、頼まれたときだけ共有シートを開く。
  ///
  /// releaseビルドには含めない。
  enum MeasurementLog {
    static func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
      do {
        switch call.method {
        case "append":
          guard let arguments = call.arguments as? [String: String],
            let header = arguments["header"], let row = arguments["row"]
          else {
            result(FlutterError(code: "arguments", message: "記録する値がありません", details: nil))
            return
          }
          try append(row, header: header)
          result(nil)
        case "share":
          result(try share())
        default:
          result(FlutterMethodNotImplemented)
        }
      } catch {
        result(FlutterError(code: "file", message: error.localizedDescription, details: nil))
      }
    }

    private static func fileURL() throws -> URL {
      try FileManager.default
        .url(for: .documentDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        .appendingPathComponent("hinata-measurements.csv")
    }

    private static func append(_ row: String, header: String) throws {
      let url = try fileURL()
      if !FileManager.default.fileExists(atPath: url.path) {
        // 先頭の印がないと、Excelで日本語が文字化けする。
        try Data("\u{FEFF}\(header)\n".utf8).write(to: url)
      }
      let file = try FileHandle(forWritingTo: url)
      defer { try? file.close() }
      try file.seekToEnd()
      try file.write(contentsOf: Data("\(row)\n".utf8))
    }

    private static func share() throws -> Bool {
      let url = try fileURL()
      let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
      guard FileManager.default.fileExists(atPath: url.path),
        let root = scenes.first?.windows.first(where: \.isKeyWindow)?.rootViewController
      else { return false }
      let sheet = UIActivityViewController(activityItems: [url], applicationActivities: nil)
      root.present(sheet, animated: true)
      return true
    }
  }
#endif
