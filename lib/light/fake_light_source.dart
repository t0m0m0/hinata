import 'dart:async';
import 'dart:math';

import 'package:hinata/gate/exposure.dart';
import 'package:hinata/light/light_source.dart';

/// 決めた明るさを流す偽物。テストとシミュレータで使う。
class FakeLightSource implements LightSource {
  /// [ev] の明るさで始める。
  FakeLightSource({this.ev = 5, this.access = LightAccess.granted});

  /// 流す明るさ。nullのあいだは何も流さない。
  double? ev;

  /// 許可を求められたときの答え。
  LightAccess access;

  /// 今、購読されているか。実機でカメラが動いている状態にあたる。
  bool isActive = false;

  @override
  Future<LightAccess> requestAccess() async => access;

  @override
  Stream<Exposure> readings(Duration interval) {
    Timer? timer;
    late final StreamController<Exposure> controller;
    controller = StreamController<Exposure>(
      onListen: () {
        isActive = true;
        timer = Timer.periodic(interval, (_) {
          final ev = this.ev;
          if (ev != null) controller.add(exposureOf(ev));
        });
      },
      onCancel: () async {
        isActive = false;
        timer?.cancel();
        unawaited(controller.close());
      },
    );
    return controller.stream;
  }

  /// sceneEvが [ev] になる露出を作る。
  static Exposure exposureOf(double ev) => Exposure(
    aperture: 1.78,
    shutter: 1.78 * 1.78 / pow(2, ev),
    iso: 100,
    offset: 0,
  );
}
