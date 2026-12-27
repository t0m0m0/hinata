import 'dart:math';

import 'package:hinata/gate/gate_config.dart';
import 'package:hinata/gate/light_gate.dart';

/// 画面の明るさと現像の進み具合。
///
/// 状態が急に変わっても見た目は飛ばず、決まった速さで追いかける。
/// そのため、状態の切り替わりが連続した変化に見える。
class SceneLight {
  double _glow = 0;
  double _develop = 0;

  /// 画面の明るさ。0は真っ暗、1は明るい。
  double get glow => _glow;

  /// 現像の進み具合。0は白、1は写真。
  double get develop => _develop;

  /// [elapsed] の分だけ進める。まだ動いている途中ならtrueを返す。
  bool advance(
    Duration elapsed, {
    required GateState state,
    required double openProgress,
    required double? sceneEv,
    required GateConfig config,
  }) {
    final glowTarget = switch (state) {
      GateState.locked || GateState.fading => 0.0,
      GateState.opening => openProgress * _brightness(sceneEv, config),
      GateState.open => 1.0,
    };
    // 薄れるときだけゆっくり。ほかはopenHoldと同じ速さで動く。
    final glowTime = state == GateState.fading
        ? config.fadeDuration
        : config.openHold;
    _glow = _approach(_glow, glowTarget, elapsed, glowTime);

    var developTarget = _develop;
    if (state == GateState.open) {
      developTarget = 1;
      _develop = _approach(_develop, 1, elapsed, config.developDuration);
    } else if (_glow == 0) {
      // 真っ暗になってから戻す。次に開くとき、また白から始めるため。
      developTarget = _develop = 0;
    }
    return _glow != glowTarget || _develop != developTarget;
  }

  /// openEvちょうどで半分、brightEv以上で最大の白さになる。
  static double _brightness(double? sceneEv, GateConfig config) {
    if (sceneEv == null) return 0;
    final range = max(config.brightEv - config.openEv, 1);
    return 0.5 + 0.5 * ((sceneEv - config.openEv) / range).clamp(0, 1);
  }

  static double _approach(
    double value,
    double target,
    Duration elapsed,
    Duration fullTime,
  ) {
    final step = elapsed.inMicroseconds / fullTime.inMicroseconds;
    return target > value
        ? min(target, value + step)
        : max(target, value - step);
  }
}
