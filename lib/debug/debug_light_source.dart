import 'package:hinata/gate/exposure.dart';
import 'package:hinata/light/camera_light_source.dart';
import 'package:hinata/light/fake_light_source.dart';
import 'package:hinata/light/light_source.dart';

/// 実際のカメラと偽の明るさを、動かしながら切り替えられる供給元。
///
/// カメラのないシミュレータでは、自動で偽の明るさになる。
class DebugLightSource implements LightSource {
  /// 供給元は、テストのために差し替えられる。
  DebugLightSource({LightSource? real, FakeLightSource? fake})
    : _real = real ?? const CameraLightSource(),
      fake = fake ?? FakeLightSource();

  final LightSource _real;

  /// 偽の明るさ。
  final FakeLightSource fake;

  /// 偽の明るさを使っているか。
  bool useFake = false;

  /// カメラがなく、偽の明るさしか使えないか。
  bool get isFakeOnly => _isFakeOnly;
  bool _isFakeOnly = false;

  @override
  Future<LightAccess> requestAccess() async {
    final access = await _real.requestAccess();
    if (access != LightAccess.unavailable) return access;
    _isFakeOnly = useFake = true;
    return LightAccess.granted;
  }

  @override
  Stream<Exposure> readings(Duration interval) {
    final real = _isFakeOnly
        ? fake.readings(interval)
        : _real.readings(interval);
    return real.map((exposure) {
      final ev = fake.ev;
      return useFake && ev != null ? FakeLightSource.exposureOf(ev) : exposure;
    });
  }
}
