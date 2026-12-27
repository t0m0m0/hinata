import 'package:flutter_test/flutter_test.dart';
import 'package:hinata/gate/gate_config.dart';
import 'package:hinata/gate/light_gate.dart';

void main() {
  late LightGate gate;
  late int now;

  setUp(() {
    gate = LightGate(const GateConfig());
    now = 0;
  });

  /// [ms] ミリ秒のあいだ、0.1秒ごとに [ev] を渡す。nullは値が来ない状態。
  void shine(double? ev, int ms) {
    for (final end = now + ms; now < end;) {
      now += 100;
      gate.update(Duration(milliseconds: now), sceneEv: ev);
    }
  }

  void open() {
    shine(14, 1200);
    expect(gate.state, GateState.open);
  }

  void fade() {
    open();
    shine(5, 10100);
    expect(gate.state, GateState.fading);
  }

  test('最初はlocked', () => expect(gate.state, GateState.locked));

  test('openEv以上ですぐopeningになる', () {
    shine(10.99, 5000);
    expect(gate.state, GateState.locked);
    shine(11, 100);
    expect(gate.state, GateState.opening);
  });

  test('0.9秒だけ明るくても開かない', () {
    shine(14, 100); // ここでopeningに入る
    shine(14, 900);
    expect(gate.state, GateState.opening);
    shine(5, 100);
    expect(gate.state, GateState.locked);
  });

  test('明るさが1秒続くと開く', () {
    shine(14, 100);
    shine(14, 1000);
    expect(gate.state, GateState.open);
  });

  test('途切れたら、続いた時間は数え直しになる', () {
    shine(14, 800);
    shine(5, 100);
    shine(14, 800);
    expect(gate.state, GateState.opening);
  });

  test('開いた後、sceneEvが9に下がっても閉じない', () {
    open();
    shine(9, 60000);
    expect(gate.state, GateState.open);
  });

  test('keepEv未満が10秒続くとfadingになる', () {
    open();
    shine(7.9, 100);
    shine(7.9, 9900);
    expect(gate.state, GateState.open);
    shine(7.9, 100);
    expect(gate.state, GateState.fading);
  });

  test('暗さが途切れたら、10秒は数え直しになる', () {
    open();
    shine(5, 9000);
    shine(9, 100);
    shine(5, 9000);
    expect(gate.state, GateState.open);
  });

  test('薄れる途中で明るくなればopenに戻る', () {
    fade();
    shine(5, 1500);
    shine(8, 100);
    expect(gate.state, GateState.open);
  });

  test('薄れきるとlockedになる', () {
    fade();
    shine(5, 2900);
    expect(gate.state, GateState.fading);
    shine(5, 100);
    expect(gate.state, GateState.locked);
  });

  test('どの状態からでも、背面に回るとlockedになる', () {
    for (final prepare in [() => shine(14, 100), open, fade]) {
      prepare();
      gate.enterBackground();
      expect(gate.state, GateState.locked);
    }
  });

  test('背面に回る前の明るさでは開かない', () {
    open();
    gate.enterBackground();
    shine(null, 1500);
    expect(gate.state, GateState.locked);
  });

  test('値が少し途切れても、開いたままでいる', () {
    open();
    for (var i = 0; i < 20; i++) {
      shine(null, 1500);
      shine(14, 100);
    }
    expect(gate.state, GateState.open);
  });

  test('値が来なくなったら暗いとみなして閉じる', () {
    open();
    shine(null, 2000 + 10000 + 3000 + 500);
    expect(gate.state, GateState.locked);
  });

  test('不正な値は捨てる', () {
    open();
    for (final bad in [double.nan, double.infinity, -double.infinity]) {
      shine(bad, 1000);
      shine(14, 100);
    }
    expect(gate.state, GateState.open);

    gate.enterBackground();
    shine(double.infinity, 5000);
    expect(gate.state, GateState.locked);
  });

  test('openProgressはopenHoldのあいだに0から1へ進む', () {
    expect(gate.openProgress, 0);
    shine(14, 100);
    shine(14, 500);
    expect(gate.openProgress, closeTo(0.5, 1e-9));
    shine(14, 500);
    expect(gate.openProgress, 1);
  });

  test('しきい値は途中で変えられる', () {
    gate.config = gate.config.copyWith(openEv: 6);
    shine(7, 1200);
    expect(gate.state, GateState.open);
  });
}
