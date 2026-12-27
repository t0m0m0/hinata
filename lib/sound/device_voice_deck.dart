import 'package:flutter/services.dart';
import 'package:hinata/sound/voice_deck.dart';

/// iPhoneのスピーカー、イヤホン、マイクを使う実機用のデッキ。
class DeviceVoiceDeck implements VoiceDeck {
  /// Swift側の VoiceDeck とつながる。
  DeviceVoiceDeck();

  static const _channel = MethodChannel('hinata/voice');
  static const _events = EventChannel('hinata/voice-events');

  @override
  late final Stream<VoiceEvent> events = _events
      .receiveBroadcastStream()
      .map((name) => VoiceEvent.values.asNameMap()[name])
      .where((event) => event != null)
      .cast<VoiceEvent>();

  @override
  Future<bool> hasHeadphones() async =>
      await _channel.invokeMethod<bool>('hasHeadphones') ?? false;

  @override
  Future<void> play(String path, {required String title}) =>
      _channel.invokeMethod('play', {'path': path, 'title': title});

  @override
  Future<void> pause() => _channel.invokeMethod('pause');

  @override
  Future<void> resume() => _channel.invokeMethod('resume');

  @override
  Future<void> stop() => _channel.invokeMethod('stop');

  @override
  Future<MicAccess> micAccess() => _access('micAccess');

  @override
  Future<MicAccess> requestMic() => _access('requestMic');

  Future<MicAccess> _access(String method) async {
    final name = await _channel.invokeMethod<String>(method);
    return MicAccess.values.asNameMap()[name] ?? MicAccess.denied;
  }

  @override
  Future<void> startRecording(String path, {required Duration limit}) =>
      _channel.invokeMethod('startRecording', {
        'path': path,
        'seconds': limit.inMilliseconds / Duration.millisecondsPerSecond,
      });

  @override
  Future<void> stopRecording() => _channel.invokeMethod('stopRecording');
}
