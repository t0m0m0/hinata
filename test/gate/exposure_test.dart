import 'package:flutter_test/flutter_test.dart';
import 'package:hinata/gate/exposure.dart';

void main() {
  Exposure exposure({
    double aperture = 1.78,
    double shutter = 1 / 1000,
    double iso = 50,
    double offset = 0,
  }) =>
      Exposure(aperture: aperture, shutter: shutter, iso: iso, offset: offset);

  test('明るい屋外の露出値からev100を求める', () {
    expect(exposure().ev100, closeTo(12.63, 0.01));
  });

  test('暗い室内の露出値からev100を求める', () {
    expect(exposure(shutter: 1 / 60, iso: 400).ev100, closeTo(5.57, 0.01));
  });

  test('sceneEvはev100にoffsetを足した値になる', () {
    expect(exposure(offset: 1.5).sceneEv, closeTo(14.13, 0.01));
    expect(exposure(offset: -2).sceneEv, closeTo(10.63, 0.01));
  });

  test('不正な値はnullになり、落ちない', () {
    const bad = [0.0, -1.0, double.nan, double.infinity];
    for (final value in bad) {
      expect(exposure(shutter: value).sceneEv, isNull, reason: 't=$value');
      expect(exposure(iso: value).sceneEv, isNull, reason: 'ISO=$value');
      expect(exposure(aperture: value).sceneEv, isNull, reason: 'N=$value');
    }
    expect(exposure(offset: double.nan).sceneEv, isNull);
    expect(exposure(offset: double.negativeInfinity).sceneEv, isNull);
  });
}
