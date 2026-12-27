import 'package:hinata/gate/gate_config.dart';

/// 画面が今どの段階にあるか。
enum GateState {
  /// 閉じている。
  locked,

  /// 明るさが足りていて、開くのを待っている。
  opening,

  /// 開いている。
  open,

  /// 暗さが続き、薄れている。
  fading,
}

/// 明るさと時刻だけから、開くか閉じるかを決める。
class LightGate {
  /// [config] のしきい値で始める。最初は閉じている。
  LightGate(this.config);

  /// 判定に使う数値。計測しながら差し替えられる。
  GateConfig config;

  GateState _state = GateState.locked;
  Duration _now = Duration.zero;
  Duration _enteredAt = Duration.zero;
  Duration? _darkSince;
  Duration? _lightAt;
  double? _ev;

  /// 今の状態。
  GateState get state => _state;

  /// 開くまでの進み具合。0から1。
  double get openProgress => switch (_state) {
    GateState.locked => 0,
    GateState.opening =>
      (_elapsed.inMicroseconds / config.openHold.inMicroseconds).clamp(0, 1),
    GateState.open || GateState.fading => 1,
  };

  Duration get _elapsed => _now - _enteredAt;

  /// 時刻を [now] まで進める。新しい明るさがあれば [sceneEv] に渡す。
  ///
  /// 値が来ないあいだも、時間の経過を伝えるために呼び続ける。
  void update(Duration now, {double? sceneEv}) {
    _now = now;
    if (sceneEv != null && sceneEv.isFinite) {
      _ev = sceneEv;
      _lightAt = now;
    }
    _step(_currentEv);
  }

  /// アプリが背面に回った。
  ///
  /// 「背面に回ったら閉じる」はフェーズ1だけの規則なので、ここだけに書く。
  void enterBackground() {
    _ev = null;
    _lightAt = null;
    _enter(GateState.locked);
  }

  /// 判定に使う明るさ。値が途絶えていれば、真っ暗として扱う。
  double get _currentEv {
    final ev = _ev;
    final lightAt = _lightAt;
    if (ev == null || lightAt == null || _now - lightAt > config.staleAfter) {
      return double.negativeInfinity;
    }
    return ev;
  }

  void _step(double ev) {
    switch (_state) {
      case GateState.locked:
        if (ev >= config.openEv) _enter(GateState.opening);
      case GateState.opening:
        if (ev < config.openEv) {
          _enter(GateState.locked);
        } else if (_elapsed >= config.openHold) {
          _enter(GateState.open);
        }
      case GateState.open:
        if (ev >= config.keepEv) {
          _darkSince = null;
          return;
        }
        final darkSince = _darkSince ??= _now;
        if (_now - darkSince >= config.fadeAfter) _enter(GateState.fading);
      case GateState.fading:
        if (ev >= config.keepEv) {
          _enter(GateState.open);
        } else if (_elapsed >= config.fadeDuration) {
          _enter(GateState.locked);
        }
    }
  }

  void _enter(GateState next) {
    _state = next;
    _enteredAt = _now;
    _darkSince = null;
  }
}
