/// マイクを使えるかどうか。
enum MicAccess {
  /// 使える。
  granted,

  /// 断られている。
  denied,

  /// まだ尋ねていない。
  undetermined,
}

/// 声の再生と録音で起きたこと。
enum VoiceEvent {
  /// 流れ始めた。または再開した。
  playing,

  /// 止まった。ロック画面からの操作、電話、イヤホンが外れたときなど。
  paused,

  /// 最後まで流れた。または流せなくなった。
  finished,

  /// 最長時間に達するか、割り込みがあって、録音が終わった。
  recorded,
}

/// 声を流し、録る。
abstract interface class VoiceDeck {
  /// 端末側で起きたこと。
  Stream<VoiceEvent> get events;

  /// イヤホンがつながっているか。
  Future<bool> hasHeadphones();

  /// [path] の声を流す。[title] はロック画面に出る。
  Future<void> play(String path, {required String title});

  /// 一時停止する。
  Future<void> pause();

  /// 続きから流す。
  Future<void> resume();

  /// 流すのをやめる。
  Future<void> stop();

  /// マイクを使えるか。尋ねはしない。
  Future<MicAccess> micAccess();

  /// マイクを使ってよいか尋ねる。
  Future<MicAccess> requestMic();

  /// [path] に録り始める。[limit] で自動的に終わる。
  Future<void> startRecording(String path, {required Duration limit});

  /// 録り終える。すでに終わっていれば何もしない。
  Future<void> stopRecording();
}
