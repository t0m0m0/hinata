import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hinata/app/gate_controller.dart';
import 'package:hinata/debug/debug_light_source.dart';
import 'package:hinata/debug/debug_overlay.dart';
import 'package:hinata/debug/debug_slider.dart';
import 'package:hinata/debug/measurement_log.dart';
import 'package:hinata/light/fake_light_source.dart';
import 'package:hinata/light/light_source.dart';
import 'package:hinata/main.dart';

void main() {
  late GateController controller;
  late List<MethodCall> calls;

  Future<void> show(WidgetTester tester, LightAccess access) async {
    calls = [];
    const channel = MethodChannel('hinata/measurements');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return call.method == 'share' ? true : null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    final source = DebugLightSource(
      real: FakeLightSource(ev: 6, access: access),
    );
    controller = GateController(source: source, now: () => Duration.zero);
    await tester.pumpWidget(
      HinataApp(
        home: DebugOverlay(
          controller: controller,
          source: source,
          child: const SizedBox.expand(),
        ),
      ),
    );
    await controller.enterForeground();
    await tester.longPressAt(const Offset(400, 580));
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('長押しで計測値を出し、もう一度で消す', (tester) async {
    await show(tester, LightAccess.granted);
    expect(find.text('状態 locked'), findsOneWidget);
    expect(find.textContaining('sceneEv 6.00'), findsOneWidget);
    await tester.longPressAt(const Offset(400, 580));
    await tester.pump();
    expect(find.text('状態 locked'), findsNothing);
    controller.dispose();
  });

  testWidgets('openEvはkeepEvより下げられない', (tester) async {
    await show(tester, LightAccess.granted);
    final sliders = tester.widgetList<DebugSlider>(find.byType(DebugSlider));
    expect(sliders, hasLength(2));
    sliders.first.onChanged(3);
    expect(controller.config.openEv, controller.config.keepEv);
    controller.dispose();
  });

  testWidgets('カメラがなければ、偽の明るさのスライダーを出す', (tester) async {
    await show(tester, LightAccess.unavailable);
    expect(controller.isDenied, isFalse);
    final slider = tester
        .widgetList<DebugSlider>(find.byType(DebugSlider))
        .singleWhere((s) => s.label == '偽の明るさ');
    slider.onChanged(14);
    await tester.pump(const Duration(seconds: 2));
    expect(controller.sceneEv, greaterThan(13));
    controller.dispose();
  });

  testWidgets('場所を選ぶと、見出しと同じ列数の1行を記録する', (tester) async {
    await show(tester, LightAccess.granted);
    await tester.tap(find.text('窓際'));
    await tester.pump();
    final arguments = calls.single.arguments as Map<Object?, Object?>;
    final row = (arguments['row']! as String).split(',');
    expect(row, hasLength(MeasurementLog.header.split(',').length));
    expect(row[1], '窓際');
    expect(find.text('窓際を記録しました'), findsOneWidget);
    controller.dispose();
  });
}
