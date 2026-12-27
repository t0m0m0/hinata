import 'package:flutter_test/flutter_test.dart';
import 'package:hinata/gate/gate_config.dart';
import 'package:hinata/gate/light_gate.dart';
import 'package:hinata/ui/scene_light.dart';

void main() {
  const config = GateConfig();
  const frame = Duration(milliseconds: 16);
  late SceneLight light;

  setUp(() => light = SceneLight());

  bool advance(
    GateState state, {
    Duration by = frame,
    double progress = 1,
    double ev = 14,
  }) => light.advance(
    by,
    state: state,
    openProgress: progress,
    sceneEv: ev,
    config: config,
  );

  test('明るいほど白くなる', () {
    advance(GateState.opening, by: config.openHold, ev: 11);
    final dim = light.glow;
    advance(GateState.opening, by: config.openHold, ev: 15);
    expect(dim, 0.5);
    expect(light.glow, 1);
  });

  test('どの状態に変わっても、見た目は1コマで飛ばない', () {
    var glow = light.glow;
    var develop = light.develop;
    const states = [
      GateState.opening,
      GateState.locked,
      GateState.opening,
      GateState.open,
      GateState.fading,
      GateState.open,
      GateState.fading,
      GateState.locked,
    ];
    for (final state in states) {
      for (var i = 0; i < 40; i++) {
        advance(state);
        expect((light.glow - glow).abs(), lessThan(0.02));
        // 真っ暗なときに戻るのは見えないので、数えない。
        if (light.glow > 0) {
          expect((light.develop - develop).abs(), lessThan(0.02));
        }
        glow = light.glow;
        develop = light.develop;
      }
    }
  });

  test('薄れる途中で戻っても、写真は白くならない', () {
    advance(GateState.open, by: config.developDuration);
    advance(GateState.fading, by: config.fadeDuration * 0.5);
    expect(light.glow, closeTo(0.5, 1e-6));
    advance(GateState.open);
    expect(light.develop, 1);
  });

  test('閉じきると、次はまた白から始まる', () {
    advance(GateState.open, by: config.developDuration);
    advance(GateState.fading, by: config.fadeDuration);
    expect(light.glow, 0);
    expect(light.develop, 0);
  });

  test('落ち着いたら動きが止まる', () {
    expect(advance(GateState.locked), isFalse);
    expect(advance(GateState.open), isTrue);
    expect(advance(GateState.open, by: config.developDuration), isFalse);
  });
}
