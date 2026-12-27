import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:hinata/gate/ev_smoother.dart';
import 'package:hinata/gate/exposure.dart';
import 'package:hinata/gate/gate_config.dart';
import 'package:hinata/gate/light_gate.dart';
import 'package:hinata/light/light_source.dart';

/// 供給元と判定をつなぎ、結果を画面へ知らせる。
class GateController extends ChangeNotifier {
  /// [now] は、戻ることのない経過時間を返す。
  GateController({
    required this._source,
    required this._now,
    GateConfig config = const GateConfig(),
  }) : _gate = LightGate(config);

  final LightSource _source;
  final Duration Function() _now;
  final LightGate _gate;
  final EvSmoother _smoother = EvSmoother();

  StreamSubscription<Exposure>? _readings;
  Timer? _ticker;
  LightAccess? _access;
  Exposure? _exposure;
  bool _isForeground = false;
  bool _isRequesting = false;

  /// 今の状態。
  GateState get state => _gate.state;

  /// 開くまでの進み具合。0から1。
  double get openProgress => _gate.openProgress;

  /// ならした明るさ。まだなければnull。
  double? get sceneEv => _smoother.value;

  /// 最後に読んだ露出。計測の表示に使う。
  Exposure? get exposure => _exposure;

  /// カメラを断られているか。
  bool get isDenied => switch (_access) {
    LightAccess.denied || LightAccess.unavailable => true,
    LightAccess.granted || null => false,
  };

  /// 判定に使う数値。
  GateConfig get config => _gate.config;
  set config(GateConfig value) {
    _gate.config = value;
    notifyListeners();
  }

  /// アプリが前面に来た。許可を確かめ、測り始める。
  Future<void> enterForeground() async {
    _isForeground = true;
    // 許可を求める画面が閉じたときにも呼ばれるので、二重に始めない。
    if (_isRequesting || _readings != null) return;
    _isRequesting = true;
    try {
      _access = await _source.requestAccess();
    } finally {
      _isRequesting = false;
    }
    // 答えを待つあいだに、背面へ回ったり破棄されたりしていることがある。
    if (!_isForeground) return;
    if (_access == LightAccess.granted) _startReading();
    notifyListeners();
  }

  /// アプリが背面に回った。カメラを止めて閉じる。
  void enterBackground() {
    if (!_isForeground) return;
    _isForeground = false;
    _stopReading();
    _gate.enterBackground();
    _smoother.reset();
    _exposure = null;
    notifyListeners();
  }

  void _startReading() {
    _readings = _source
        .readings(config.sampleInterval)
        .listen(
          _onReading,
          // 値が来なければLightGateが暗いとみなすので、ここでは落とさない。
          onError: (Object error) => debugPrint('明るさを読めません: $error'),
        );
    // カメラが止まっても時間が進むように、値の到着とは別に動かす。
    _ticker = Timer.periodic(config.sampleInterval, (_) {
      _gate.update(_now());
      notifyListeners();
    });
  }

  void _stopReading() {
    unawaited(_readings?.cancel());
    _readings = null;
    _ticker?.cancel();
    _ticker = null;
  }

  void _onReading(Exposure exposure) {
    _exposure = exposure;
    final sceneEv = exposure.sceneEv;
    if (sceneEv == null) return;
    _gate.update(
      _now(),
      sceneEv: _smoother.add(sceneEv, smoothing: config.smoothing),
    );
    notifyListeners();
  }

  @override
  void dispose() {
    _isForeground = false;
    _stopReading();
    super.dispose();
  }
}
