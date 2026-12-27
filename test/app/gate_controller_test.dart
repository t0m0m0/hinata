import 'package:flutter_test/flutter_test.dart';
import 'package:hinata/app/gate_controller.dart';
import 'package:hinata/gate/light_gate.dart';
import 'package:hinata/light/camera_light_source.dart';
import 'package:hinata/light/fake_light_source.dart';
import 'package:hinata/light/light_source.dart';

void main() {
  late FakeLightSource source;

  /// testWidgetsの擬似的な時計で動く制御を作る。
  GateController controllerOf(WidgetTester tester) {
    final start = tester.binding.clock.now();
    final controller = GateController(
      source: source,
      now: () => tester.binding.clock.now().difference(start),
    );
    addTearDown(controller.dispose);
    return controller;
  }

  setUp(() => source = FakeLightSource());

  testWidgets('室内から空へかざすと、3秒以内に開く', (tester) async {
    final controller = controllerOf(tester);
    await controller.enterForeground();
    await tester.pump(const Duration(seconds: 2));
    expect(controller.state, GateState.locked);

    source.ev = 12; // 屋外の曇り
    await tester.pump(const Duration(seconds: 3));
    expect(controller.state, GateState.open);
    controller.enterBackground();
  });

  testWidgets('カメラは前面にあるあいだだけ動く', (tester) async {
    final controller = controllerOf(tester);
    expect(source.isActive, isFalse);
    await controller.enterForeground();
    expect(source.isActive, isTrue);
    controller.enterBackground();
    expect(source.isActive, isFalse);
  });

  testWidgets('背面から戻ると、前の明るさを忘れて閉じている', (tester) async {
    source.ev = 14;
    final controller = controllerOf(tester);
    await controller.enterForeground();
    await tester.pump(const Duration(seconds: 2));
    expect(controller.state, GateState.open);

    controller.enterBackground();
    expect(controller.state, GateState.locked);
    expect(controller.sceneEv, isNull);

    source.ev = 5;
    await controller.enterForeground();
    await tester.pump(const Duration(seconds: 3));
    expect(controller.state, GateState.locked);
    controller.enterBackground();
  });

  testWidgets('許可の答えを待つあいだに背面へ回ったら、カメラを動かさない', (tester) async {
    final controller = controllerOf(tester);
    final started = controller.enterForeground();
    controller.enterBackground();
    await started;
    expect(source.isActive, isFalse);
  });

  testWidgets('前面に来た知らせが重なっても、二重に始めない', (tester) async {
    final controller = controllerOf(tester);
    await Future.wait([
      controller.enterForeground(),
      controller.enterForeground(),
    ]);
    await controller.enterForeground();
    controller.enterBackground();
    expect(source.isActive, isFalse);
  });

  testWidgets('カメラを断られても落ちず、許可されたら動き出す', (tester) async {
    source.access = LightAccess.denied;
    final controller = controllerOf(tester);
    await controller.enterForeground();
    expect(controller.isDenied, isTrue);
    expect(source.isActive, isFalse);

    controller.enterBackground();
    source.access = LightAccess.granted;
    await controller.enterForeground();
    expect(controller.isDenied, isFalse);
    expect(source.isActive, isTrue);
    controller.enterBackground();
  });

  testWidgets('カメラの値が途絶えると、いずれ閉じる', (tester) async {
    source.ev = 14;
    final controller = controllerOf(tester);
    await controller.enterForeground();
    await tester.pump(const Duration(seconds: 2));
    source.ev = null;
    await tester.pump(const Duration(seconds: 16));
    expect(controller.state, GateState.locked);
    controller.enterBackground();
  });

  test('Swiftから壊れた値が届いても落ちない', () {
    for (final event in [
      null,
      'x',
      <Object?, Object?>{},
      {'iso': 'a', 'shutter': null},
    ]) {
      expect(exposureFromEvent(event).sceneEv, isNull);
    }
    final exposure = exposureFromEvent({
      'aperture': 1.78,
      'shutter': 0.001,
      'iso': 50,
      'offset': 0,
    });
    expect(exposure.sceneEv, closeTo(12.63, 0.01));
  });
}
