import AVFoundation
import Flutter
import MediaPlayer
import UIKit

/// 声を流し、録る。ロック画面やイヤホンからの操作も受ける。
final class VoiceDeck: NSObject, FlutterStreamHandler {
  private enum Event: String {
    case playing, paused, finished, recorded
  }

  private struct InvalidArguments: LocalizedError {
    var errorDescription: String? { "引数が足りません" }
  }

  private struct AudioFailure: LocalizedError {
    var errorDescription: String? { "音声を始められませんでした" }
  }

  private let session = AVAudioSession.sharedInstance()
  private var sink: FlutterEventSink?
  private var player: AVAudioPlayer?
  private var recorder: AVAudioRecorder?

  override init() {
    super.init()
    let center = NotificationCenter.default
    center.addObserver(
      self, selector: #selector(onInterruption), name: AVAudioSession.interruptionNotification,
      object: nil)
    center.addObserver(
      self, selector: #selector(onRouteChange), name: AVAudioSession.routeChangeNotification,
      object: nil)
    center.addObserver(
      self, selector: #selector(onReset), name: AVAudioSession.mediaServicesWereResetNotification,
      object: nil)
    addRemoteCommands()
  }

  func onListen(
    withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink
  ) -> FlutterError? {
    sink = events
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    sink = nil
    return nil
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let arguments = call.arguments as? [String: Any]
    do {
      switch call.method {
      case "hasHeadphones":
        result(hasHeadphones)
      case "play":
        guard let path = arguments?["path"] as? String, let title = arguments?["title"] as? String
        else { throw InvalidArguments() }
        try play(path, title: title)
        result(nil)
      case "pause":
        pause()
        result(nil)
      case "resume":
        try resume()
        result(nil)
      case "stop":
        endPlaying()
        result(nil)
      case "micAccess":
        result(micAccess)
      case "requestMic":
        requestMic { result($0 ? "granted" : "denied") }
      case "startRecording":
        guard let path = arguments?["path"] as? String,
          let seconds = arguments?["seconds"] as? Double
        else { throw InvalidArguments() }
        try startRecording(path, seconds: seconds)
        result(nil)
      case "stopRecording":
        endRecording()
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    } catch {
      result(FlutterError(code: "voice", message: error.localizedDescription, details: nil))
    }
  }

  private func send(_ event: Event) {
    sink?(event.rawValue)
  }

  private func deactivate() {
    // 止めていた音楽などを、元のアプリが再開できるようにする。
    try? session.setActive(false, options: .notifyOthersOnDeactivation)
  }
}

// MARK: - 再生

extension VoiceDeck: AVAudioPlayerDelegate {
  private var hasHeadphones: Bool {
    let ports: Set<AVAudioSession.Port> = [
      .headphones, .bluetoothA2DP, .bluetoothLE, .bluetoothHFP, .usbAudio,
    ]
    return session.currentRoute.outputs.contains { ports.contains($0.portType) }
  }

  private func play(_ path: String, title: String) throws {
    endPlaying()
    let player = try AVAudioPlayer(contentsOf: URL(fileURLWithPath: path))
    player.delegate = self
    try session.setCategory(.playback, mode: .spokenAudio)
    try session.setActive(true)
    guard player.play() else {
      deactivate()
      throw AudioFailure()
    }
    self.player = player
    MPNowPlayingInfoCenter.default().nowPlayingInfo = [
      MPMediaItemPropertyTitle: title,
      MPMediaItemPropertyPlaybackDuration: player.duration,
    ]
    updateNowPlaying()
    send(.playing)
  }

  private func pause() {
    guard let player else { return }
    player.pause()
    updateNowPlaying()
    send(.paused)
  }

  private func resume() throws {
    guard let player else { return }
    try session.setActive(true)
    guard player.play() else { throw AudioFailure() }
    updateNowPlaying()
    send(.playing)
  }

  private func endPlaying() {
    guard let player else { return }
    player.delegate = nil
    player.stop()
    self.player = nil
    MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    deactivate()
  }

  private func updateNowPlaying() {
    guard let player else { return }
    let center = MPNowPlayingInfoCenter.default()
    center.nowPlayingInfo?[MPNowPlayingInfoPropertyElapsedPlaybackTime] = player.currentTime
    center.nowPlayingInfo?[MPNowPlayingInfoPropertyPlaybackRate] = player.isPlaying ? 1.0 : 0.0
  }

  /// 流れ終わったことを伝える。
  private func finishPlaying() {
    // 背面では音が止まるとすぐ休止するので、Dart側が閉じ終えるまで待ってもらう。
    let application = UIApplication.shared
    var task = UIBackgroundTaskIdentifier.invalid
    let endTask = {
      guard task != .invalid else { return }
      application.endBackgroundTask(task)
      task = .invalid
    }
    task = application.beginBackgroundTask(expirationHandler: endTask)
    DispatchQueue.main.asyncAfter(deadline: .now() + 3, execute: endTask)
    endPlaying()
    send(.finished)
  }

  func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
    DispatchQueue.main.async {
      if player === self.player { self.finishPlaying() }
    }
  }

  private func addRemoteCommands() {
    let commands = MPRemoteCommandCenter.shared()
    commands.playCommand.addTarget { [weak self] _ in self?.remoteResume() ?? .commandFailed }
    commands.pauseCommand.addTarget { [weak self] _ in self?.remotePause() ?? .commandFailed }
    commands.togglePlayPauseCommand.addTarget { [weak self] _ in
      guard let self else { return .commandFailed }
      return self.player?.isPlaying == true ? self.remotePause() : self.remoteResume()
    }
  }

  private func remotePause() -> MPRemoteCommandHandlerStatus {
    guard player != nil else { return .noActionableNowPlayingItem }
    pause()
    return .success
  }

  private func remoteResume() -> MPRemoteCommandHandlerStatus {
    guard player != nil else { return .noActionableNowPlayingItem }
    do {
      try resume()
      return .success
    } catch {
      return .commandFailed
    }
  }
}

// MARK: - 録音

extension VoiceDeck: AVAudioRecorderDelegate {
  private var micAccess: String {
    if #available(iOS 17, *) {
      switch AVAudioApplication.shared.recordPermission {
      case .granted: return "granted"
      case .undetermined: return "undetermined"
      default: return "denied"
      }
    }
    switch session.recordPermission {
    case .granted: return "granted"
    case .undetermined: return "undetermined"
    default: return "denied"
    }
  }

  private func requestMic(completion: @escaping (Bool) -> Void) {
    let answer = { (isGranted: Bool) in DispatchQueue.main.async { completion(isGranted) } }
    if #available(iOS 17, *) {
      AVAudioApplication.requestRecordPermission(completionHandler: answer)
    } else {
      session.requestRecordPermission(answer)
    }
  }

  private func startRecording(_ path: String, seconds: Double) throws {
    endPlaying()
    endRecording()
    try session.setCategory(.record, mode: .default)
    try session.setActive(true)
    do {
      let recorder = try AVAudioRecorder(
        url: URL(fileURLWithPath: path),
        settings: [
          AVFormatIDKey: kAudioFormatMPEG4AAC,
          AVSampleRateKey: 44_100,
          AVNumberOfChannelsKey: 1,
        ])
      recorder.delegate = self
      guard recorder.record(forDuration: seconds) else { throw AudioFailure() }
      self.recorder = recorder
    } catch {
      deactivate()
      throw error
    }
  }

  private func endRecording() {
    guard let recorder else { return }
    recorder.delegate = nil
    recorder.stop()
    self.recorder = nil
    deactivate()
  }

  func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully flag: Bool) {
    DispatchQueue.main.async {
      guard recorder === self.recorder else { return }
      self.endRecording()
      self.send(.recorded)
    }
  }
}

// MARK: - 割り込み

extension VoiceDeck {
  /// 電話などで中断した。終わっても、勝手には再開しない。
  @objc private func onInterruption(_ notification: Notification) {
    let type = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
    guard type == AVAudioSession.InterruptionType.began.rawValue else { return }
    DispatchQueue.main.async {
      self.pause()
      guard self.recorder != nil else { return }
      self.endRecording()
      self.send(.recorded)
    }
  }

  /// イヤホンが外れたら、まわりに声が流れないように止める。
  @objc private func onRouteChange(_ notification: Notification) {
    let reason = notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
    guard reason == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue else { return }
    DispatchQueue.main.async { self.pause() }
  }

  /// 端末の音声の仕組みが立て直された。続きは流せないので終わりにする。
  @objc private func onReset(_ notification: Notification) {
    DispatchQueue.main.async {
      if self.player != nil { self.finishPlaying() }
      guard self.recorder != nil else { return }
      self.endRecording()
      self.send(.recorded)
    }
  }
}
