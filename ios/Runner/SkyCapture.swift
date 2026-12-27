import AVFoundation
import CoreImage

/// 空の1枚を、写真としてファイルに書く。
///
/// 映像を画像にする処理は、このファイルだけに置く（`tool/rules.dart` で検査する）。
enum SkyCapture {
  private static let context = CIContext()

  /// 書けたら `true` を返す。位置情報は初めから含まれない。
  static func write(_ sampleBuffer: CMSampleBuffer, to path: String) -> Bool {
    guard let pixels = CMSampleBufferGetImageBuffer(sampleBuffer),
      let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)
    else { return false }
    // 背面カメラの映像は横向きで届くので、縦に持った向きへ直す。
    let image = CIImage(cvPixelBuffer: pixels).oriented(.right)
    do {
      try context.writeJPEGRepresentation(
        of: image, to: URL(fileURLWithPath: path), colorSpace: colorSpace)
      return true
    } catch {
      return false
    }
  }
}
