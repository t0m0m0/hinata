import 'package:flutter/services.dart';
import 'package:hinata/gate/exposure.dart';
import 'package:hinata/light/light_source.dart';

/// 背面カメラの露出値を使う、実機用の供給元。
class CameraLightSource implements LightSource {
  /// Swift側の LightMeter とつながる。
  const CameraLightSource();

  static const _system = MethodChannel('hinata/system');
  static const _light = EventChannel('hinata/light');

  @override
  Future<LightAccess> requestAccess() async {
    final name = await _system.invokeMethod<String>('requestCameraAccess');
    return LightAccess.values.asNameMap()[name] ?? LightAccess.unavailable;
  }

  @override
  Stream<Exposure> readings(Duration interval) => _light
      .receiveBroadcastStream(interval.inMilliseconds)
      .map(exposureFromEvent);
}

/// Swiftから届いた値を読む。形が違えば、捨てられる値にする。
Exposure exposureFromEvent(Object? event) {
  final map = event is Map<Object?, Object?>
      ? event
      : const <Object?, Object?>{};
  double read(String key) => switch (map[key]) {
    final num value => value.toDouble(),
    _ => double.nan,
  };
  return Exposure(
    aperture: read('aperture'),
    shutter: read('shutter'),
    iso: read('iso'),
    offset: read('offset'),
  );
}
