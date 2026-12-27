import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:hinata/app/gate_controller.dart';
import 'package:hinata/diary/day.dart';
import 'package:hinata/diary/diary_store.dart';
import 'package:hinata/diary/entry.dart';
import 'package:hinata/gate/gate_config.dart';
import 'package:hinata/gate/light_gate.dart';
import 'package:hinata/light/sky_camera.dart';
import 'package:hinata/sound/voice_deck.dart';

/// 開いた後、今どの場面にいるか。
enum DayStep {
  /// まだ今日の分がない。前回の声を聴くか、今日の声を録れる。
  ready,

  /// 声が流れている。
  playing,

  /// 声を一時停止している。
  paused,

  /// 録音している。
  recording,

  /// 録った声を、残すか決めるところ。
  reviewing,

  /// 今日の分を残し終えた。
  done,
}

/// 利用者に知らせること。
enum DayNotice {
  /// 録音が短すぎた。
  tooShort,

  /// マイクを使えるようになった。もう一度押せば録れる。
  micReady,

  /// マイクを断られている。
  micDenied,

  /// 録れなかった。
  recordFailed,

  /// 流せなかった。
  playFailed,

  /// 残せなかった、または消せなかった。
  storageFailed,
}

/// 開いてから閉じるまでの、空と声の流れを決める。
class DayController extends ChangeNotifier {
  /// [clock] は日付と経過時間を知るために使う。
  DayController({
    required this.gate,
    required this._store,
    required this._deck,
    required this._camera,
    required this._clock,
    this.config = const DayConfig(),
  }) {
    gate.addListener(_onGate);
    _events = _deck.events.listen(_onVoice);
  }

  /// 開いているかどうかの判定。
  final GateController gate;

  /// 時間の数値。
  final DayConfig config;

  final DiaryStore _store;
  final VoiceDeck _deck;
  final SkyCamera _camera;
  final DateTime Function() _clock;
  late final StreamSubscription<VoiceEvent> _events;

  GateState _gateState = GateState.locked;
  late Day _day = Day.of(_clock());
  Entry? _today;
  Entry? _previous;
  Entry? _draft;
  Day? _playedOn;
  DayNotice? _notice;
  bool _needsGuide = false;
  bool _isLoaded = false;
  bool _isPlaying = false;
  bool _isPaused = false;
  bool _isPressing = false;
  bool _isRecording = false;
  bool _isBusy = false;
  bool _isCapturing = false;
  bool _isDisposed = false;
  DateTime? _pausedAt;
  DateTime? _recordingSince;

  /// 開くたびに変わる番号。待っているあいだに閉じたことを見分ける。
  int _visit = 0;

  /// 今の場面。
  DayStep get step {
    if (_isRecording) return DayStep.recording;
    if (_isPlaying) return _isPaused ? DayStep.paused : DayStep.playing;
    if (_draft?.voicePath != null) return DayStep.reviewing;
    return _today != null ? DayStep.done : DayStep.ready;
  }

  /// どの空を見せるか、まだ決まっていないか。
  bool get isSkyPending => !_isLoaded || (_isCapturing && skyPath == null);

  /// 前回の記録。
  Entry? get previous => _previous;

  /// 前回の記録が、ちょうど昨日のものか。
  bool get isPreviousYesterday => _previous?.day.isYesterdayOf(_day) ?? false;

  /// 今日の分があるか。
  bool get hasToday => _today != null;

  /// 写真だけを残せるか。
  bool get canKeepSkyOnly => step == DayStep.ready && _draft?.skyPath != null;

  /// 聴く前に、音量の案内を見せるか。
  bool get needsGuide => _needsGuide;

  /// 知らせること。なければnull。
  DayNotice? get notice => _notice;

  /// 画面に広げる空。なければnull。
  String? get skyPath => switch (step) {
    DayStep.done => _today?.skyPath,
    DayStep.reviewing || DayStep.recording =>
      _draft?.skyPath ?? _today?.skyPath ?? _previous?.skyPath,
    DayStep.ready || DayStep.playing || DayStep.paused =>
      _draft?.voicePath != null
          ? _draft?.skyPath ?? _today?.skyPath
          : _previous?.skyPath ?? _draft?.skyPath,
  };

  /// アプリが前面に来た。
  Future<void> enterForeground() async {
    final pausedAt = _pausedAt;
    if (_isPaused &&
        pausedAt != null &&
        _clock().difference(pausedAt) >= config.pauseExpiry) {
      // 止めたまま忘れていた声で、暗い場所でも開いたままになるのを防ぐ。
      await stopListening();
    }
    await gate.enterForeground();
  }

  /// アプリが背面に回った。
  void enterBackground() {
    if (_isRecording || _isPressing) unawaited(finishRecording());
    gate.enterBackground();
  }

  void _onGate() {
    final previous = _gateState;
    final next = _gateState = gate.state;
    if (previous == next) return;
    if (previous == GateState.opening && next == GateState.open) {
      unawaited(_onOpened());
    } else if (next == GateState.locked) {
      _visit++;
      _notice = null;
      // 録音中なら、録り終えてから片付ける。
      if (!_isRecording) unawaited(_dropSkyOnlyDraft());
    }
  }

  Future<void> _onOpened() async {
    final visit = ++_visit;
    bool isStale() => _isDisposed || visit != _visit;
    try {
      final day = Day.of(_clock());
      final draft = await _store.draftOn(day);
      final today = await _store.entryOn(day);
      final previous = await _store.latestBefore(day);
      final hasSeenGuide = await _store.hasSeenGuide();
      if (isStale()) return;
      _day = day;
      _draft = draft;
      _today = today;
      _previous = previous;
      _needsGuide = !hasSeenGuide;
      _isLoaded = true;
      notifyListeners();

      if (step != DayStep.ready) return;
      await _captureSky(isStale);
      if (isStale() || !_shouldPlayByItself) return;
      final hasHeadphones = await _deck.hasHeadphones();
      if (isStale() || !hasHeadphones || !_shouldPlayByItself) return;
      await listen();
    } on FileSystemException catch (error) {
      _report(DayNotice.storageFailed, error);
    } on PlatformException catch (error) {
      // 自動で流せなくても、「聴く」ボタンが残る。
      debugPrint('準備できませんでした: $error');
    }
  }

  /// 初回は案内を見せたいので、自動では流さない。
  bool get _shouldPlayByItself =>
      step == DayStep.ready &&
      !_isPressing &&
      !_needsGuide &&
      _previous?.voicePath != null &&
      _playedOn != _day;

  Future<void> _captureSky(bool Function() isStale) async {
    final path = await _store.draftSkyPath(_day);
    _isCapturing = true;
    var isTaken = false;
    try {
      isTaken = await _camera
          .capture(path)
          .timeout(config.captureTimeout, onTimeout: () => false);
    } on PlatformException catch (error) {
      // 空が撮れなくても、声は残せる。
      debugPrint('空を撮れませんでした: $error');
    } finally {
      _isCapturing = false;
    }
    if (isStale()) return _dropSkyOnlyDraft();
    if (isTaken) {
      _draft = Entry(day: _day, skyPath: path, voicePath: _draft?.voicePath);
    }
    notifyListeners();
  }

  /// 「残す」を選ばずに閉じたので、写真を消す。録った声があれば残しておく。
  Future<void> _dropSkyOnlyDraft() async {
    if (_draft?.voicePath != null) return;
    _draft = null;
    await _guardStorage(() => _store.discardDraft(_day));
  }

  /// 声を流す。録ったばかりの声があればそれを、なければ前回の声を流す。
  Future<void> listen() async {
    final draftVoice = _draft?.voicePath;
    final path = draftVoice ?? _previous?.voicePath;
    if (path == null || _isPlaying || _isRecording || _isPressing) return;
    if (!gate.hold(GateHold.playing)) return;
    _isPlaying = true;
    _isPaused = false;
    _notice = null;
    if (draftVoice == null) _playedOn = _day;
    notifyListeners();
    try {
      await _deck.play(path, title: draftVoice == null ? '前の声' : 'きょうの声');
    } on PlatformException catch (error) {
      _endPlaying();
      _report(DayNotice.playFailed, error);
      return;
    }
    if (_needsGuide) {
      _needsGuide = false;
      await _guardStorage(_store.markGuideSeen);
    }
  }

  /// 一時停止する。
  Future<void> pause() => _guardPlaying(_deck.pause);

  /// 続きから流す。
  Future<void> resume() => _guardPlaying(_deck.resume);

  /// 途中でやめる。
  Future<void> stopListening() async {
    if (!_isPlaying) return;
    await _guardPlaying(_deck.stop);
    _endPlaying();
  }

  Future<void> _guardPlaying(Future<void> Function() action) async {
    try {
      await action();
    } on PlatformException catch (error) {
      _endPlaying();
      _report(DayNotice.playFailed, error);
    }
  }

  void _onVoice(VoiceEvent event) {
    switch (event) {
      case VoiceEvent.playing:
        _isPaused = false;
        _pausedAt = null;
      case VoiceEvent.paused:
        _isPaused = true;
        _pausedAt = _clock();
      case VoiceEvent.finished:
        _endPlaying();
        return;
      case VoiceEvent.recorded:
        unawaited(finishRecording());
        return;
    }
    notifyListeners();
  }

  void _endPlaying() {
    if (!_isPlaying) return;
    _isPlaying = false;
    _isPaused = false;
    _pausedAt = null;
    gate.releaseHold();
    if (!_isDisposed) notifyListeners();
  }

  /// 録音ボタンが押された。
  Future<void> startRecording() async {
    if (_isPressing || _isRecording || _isPlaying || _isBusy || !_isLoaded) {
      return;
    }
    _isPressing = true;
    _notice = null;
    notifyListeners();
    try {
      final access = await _deck.micAccess();
      if (access == MicAccess.undetermined) {
        // 尋ねる画面で指が離れるので、今回は録らず、もう一度押してもらう。
        _isPressing = false;
        final answer = await _deck.requestMic();
        _setNotice(
          answer == MicAccess.granted
              ? DayNotice.micReady
              : DayNotice.micDenied,
        );
        return;
      }
      if (access == MicAccess.denied) {
        _isPressing = false;
        _setNotice(DayNotice.micDenied);
        return;
      }
      final path = await _store.recordingPath(_day);
      if (!_isPressing || !gate.hold(GateHold.recording)) {
        _isPressing = false;
        return;
      }
      _isRecording = true;
      _recordingSince = _clock();
      notifyListeners();
      await _deck.startRecording(path, limit: config.recordLimit);
      // 始まる前に指が離れていたら、すぐ終える。
      if (!_isPressing) await _completeRecording();
    } on PlatformException catch (error) {
      _abandonRecording();
      _report(DayNotice.recordFailed, error);
    } on FileSystemException catch (error) {
      _abandonRecording();
      _report(DayNotice.storageFailed, error);
    }
  }

  /// 録音ボタンから指が離れた。または最長時間に達した。
  Future<void> finishRecording() async {
    if (!_isPressing) return;
    _isPressing = false;
    if (_isRecording) await _completeRecording();
  }

  Future<void> _completeRecording() async {
    final since = _recordingSince;
    if (since == null) return;
    _recordingSince = null;
    final length = _clock().difference(since);
    try {
      await _deck.stopRecording();
      if (length < config.recordMinimum) {
        await _store.discardRecording(_day);
        _notice = DayNotice.tooShort;
      } else {
        final voice = await _store.acceptRecording(_day);
        _draft = Entry(day: _day, skyPath: _draft?.skyPath, voicePath: voice);
      }
    } on PlatformException catch (error) {
      _report(DayNotice.recordFailed, error);
    } on FileSystemException catch (error) {
      _report(DayNotice.recordFailed, error);
    }
    _abandonRecording();
    if (gate.state == GateState.locked) await _dropSkyOnlyDraft();
  }

  void _abandonRecording() {
    _isPressing = false;
    _isRecording = false;
    _recordingSince = null;
    gate.releaseHold();
    if (!_isDisposed) notifyListeners();
  }

  /// 録った声と空を残す。声がなければ、空だけを残す。
  Future<void> keep() => _exclusively(() async {
    final draft = _draft;
    if (draft == null) return;
    // 録り直しなら、空は今日すでに残したものを使う。
    _today = await _store.save(
      Entry(
        day: _day,
        skyPath: draft.skyPath ?? _today?.skyPath,
        voicePath: draft.voicePath,
      ),
    );
    _draft = null;
  });

  /// 録った声を捨てる。
  Future<void> discardDraftVoice() => _exclusively(() async {
    await _store.discardDraftVoice(_day);
    final sky = _draft?.skyPath;
    _draft = sky == null ? null : Entry(day: _day, skyPath: sky);
  });

  /// 今日残した分を消す。
  Future<void> deleteToday() => _exclusively(() async {
    await _store.delete(_day);
    _today = null;
  });

  Future<void> _exclusively(Future<void> Function() action) async {
    if (_isBusy || _isPlaying || _isRecording || _isPressing) return;
    _isBusy = true;
    _notice = null;
    await _guardStorage(action);
    _isBusy = false;
    if (!_isDisposed) notifyListeners();
  }

  Future<void> _guardStorage(Future<void> Function() action) async {
    try {
      await action();
    } on FileSystemException catch (error) {
      _report(DayNotice.storageFailed, error);
    }
  }

  void _report(DayNotice notice, Object error) {
    debugPrint('$notice: $error');
    _setNotice(notice);
  }

  void _setNotice(DayNotice notice) {
    if (_isDisposed) return;
    _notice = notice;
    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    gate.removeListener(_onGate);
    unawaited(_events.cancel());
    super.dispose();
  }
}
