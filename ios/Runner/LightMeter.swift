import AVFoundation
import Flutter

/// 背面カメラの露出値を読み、Dartへ流す。
///
/// 映像は、頼まれたときの空の1枚を除いて、中身を見ずに捨てる。
final class LightMeter: NSObject, FlutterStreamHandler {
  private let session = AVCaptureSession()
  private let queue = DispatchQueue(label: "hinata.light-meter")
  private var device: AVCaptureDevice?
  private var sink: FlutterEventSink?
  private var interval: CFTimeInterval = 0
  private var lastSentAt: CFTimeInterval = 0
  private var pendingSky: (path: String, completion: (Bool) -> Void)?

  /// カメラを使う許可を求める。
  static func requestAccess(completion: @escaping (String) -> Void) {
    guard backCamera() != nil else {
      completion("unavailable")
      return
    }
    AVCaptureDevice.requestAccess(for: .video) { isGranted in
      DispatchQueue.main.async { completion(isGranted ? "granted" : "denied") }
    }
  }

  func onListen(
    withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink
  ) -> FlutterError? {
    guard let milliseconds = arguments as? Int else {
      return FlutterError(code: "arguments", message: "取得の間隔がありません", details: nil)
    }
    queue.async {
      self.interval = Double(milliseconds) / 1000
      self.lastSentAt = 0
      self.sink = events
      self.start()
    }
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    queue.async {
      self.sink = nil
      self.finishSky(false)
      self.session.stopRunning()
    }
    return nil
  }

  /// 次に届いた映像を、空の写真として `path` に書く。
  func captureSky(to path: String, completion: @escaping (Bool) -> Void) {
    queue.async {
      self.finishSky(false)
      self.pendingSky = (path, completion)
      if self.sink == nil || !self.session.isRunning { self.finishSky(false) }
    }
  }

  private func finishSky(_ isTaken: Bool) {
    guard let completion = pendingSky?.completion else { return }
    pendingSky = nil
    DispatchQueue.main.async { completion(isTaken) }
  }

  private static func backCamera() -> AVCaptureDevice? {
    // 仮想デバイスは途中でレンズが切り替わり、絞りが変わる。広角に固定する。
    AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
  }

  private func start() {
    do {
      if device == nil { try configure() }
      session.startRunning()
    } catch {
      send(FlutterError(code: "camera", message: error.localizedDescription, details: nil))
    }
  }

  private func configure() throws {
    guard let camera = Self.backCamera() else { return }
    let input = try AVCaptureDeviceInput(device: camera)
    let output = AVCaptureVideoDataOutput()
    output.alwaysDiscardsLateVideoFrames = true
    output.setSampleBufferDelegate(self, queue: queue)

    session.beginConfiguration()
    defer { session.commitConfiguration() }
    session.automaticallyConfiguresApplicationAudioSession = false
    // 空の1枚が画面いっぱいに映せる、いちばん軽い画質にする。
    session.sessionPreset = session.canSetSessionPreset(.hd1920x1080) ? .hd1920x1080 : .high
    guard session.canAddInput(input), session.canAddOutput(output) else { return }
    session.addInput(input)
    session.addOutput(output)

    if camera.isExposureModeSupported(.continuousAutoExposure) {
      try camera.lockForConfiguration()
      camera.exposureMode = .continuousAutoExposure
      camera.unlockForConfiguration()
    }
    NotificationCenter.default.addObserver(
      self, selector: #selector(restart), name: AVCaptureSession.runtimeErrorNotification,
      object: session)
    device = camera
  }

  /// カメラのサービスが落ちたとき、使っている最中なら立て直す。
  @objc private func restart() {
    queue.async {
      if self.sink != nil { self.session.startRunning() }
    }
  }

  private func send(_ event: Any) {
    guard let sink else { return }
    DispatchQueue.main.async { sink(event) }
  }
}

extension LightMeter: AVCaptureVideoDataOutputSampleBufferDelegate {
  /// 映像が届いたときだけ値を読む。カメラが止まれば値も止まり、Dart側が暗いとみなす。
  func captureOutput(
    _ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
    from connection: AVCaptureConnection
  ) {
    if let path = pendingSky?.path {
      finishSky(SkyCapture.write(sampleBuffer, to: path))
    }
    let now = CACurrentMediaTime()
    guard let device, now - lastSentAt >= interval else { return }
    lastSentAt = now
    send([
      "aperture": Double(device.lensAperture),
      "shutter": device.exposureDuration.seconds,
      "iso": Double(device.iso),
      "offset": Double(device.exposureTargetOffset),
    ])
  }
}
