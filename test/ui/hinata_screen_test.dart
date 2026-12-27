import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hinata/app/gate_controller.dart';
import 'package:hinata/gate/light_gate.dart';
import 'package:hinata/light/fake_light_source.dart';
import 'package:hinata/light/light_source.dart';
import 'package:hinata/main.dart';
import 'package:hinata/ui/copy.dart';
import 'package:hinata/ui/developing_photo.dart';
import 'package:hinata/ui/hinata_screen.dart';

void main() {
  late FakeLightSource source;
  late GateController controller;
  var settingsOpened = 0;

  Future<void> show(WidgetTester tester) async {
    settingsOpened = 0;
    final start = tester.binding.clock.now();
    controller = GateController(
      source: source,
      now: () => tester.binding.clock.now().difference(start),
    );
    addTearDown(() {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    });
    await tester.pumpWidget(
      HinataApp(
        home: HinataScreen(
          controller: controller,
          onOpenSettings: () => settingsOpened++,
        ),
      ),
    );
    await tester.pump();
  }

  /// 1コマずつ [seconds] 秒進める。
  Future<void> wait(WidgetTester tester, num seconds) async {
    for (var i = 0; i < seconds * 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  DevelopingPhoto photo(WidgetTester tester) =>
      tester.widget(find.byType(DevelopingPhoto));

  setUp(() => source = FakeLightSource());

  testWidgets('暗い場所では、文言と太陽の注意書きだけが見える', (tester) async {
    await show(tester);
    await wait(tester, 2);
    expect(find.text(Copy.locked), findsOneWidget);
    expect(find.text(Copy.sunCaution), findsOneWidget);
    expect(photo(tester).glow, 0);
    controller.dispose();
  });

  testWidgets('かざすと写真が現像され、暗くなると薄れて閉じる', (tester) async {
    await show(tester);
    source.ev = 14;
    await wait(tester, 6);
    expect(controller.state, GateState.open);
    expect(photo(tester).glow, 1);
    expect(photo(tester).develop, 1);

    source.ev = 4;
    await wait(tester, 12.5);
    expect(controller.state, GateState.fading);
    expect(photo(tester).glow, inExclusiveRange(0, 1));
    await wait(tester, 3);
    expect(controller.state, GateState.locked);
    expect(photo(tester).glow, 0);
    controller.dispose();
  });

  testWidgets('通知センターが重なっても閉じず、背面に回ると閉じる', (tester) async {
    source.ev = 14;
    await show(tester);
    await wait(tester, 3);
    final binding = tester.binding;
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    expect(controller.state, GateState.open);
    expect(source.isActive, isTrue);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    expect(controller.state, GateState.locked);
    expect(source.isActive, isFalse);
    controller.dispose();
  });

  testWidgets('カメラを断られたら、理由と設定を開くボタンを出す', (tester) async {
    source.access = LightAccess.denied;
    await show(tester);
    expect(find.text(Copy.cameraDenied), findsOneWidget);
    await tester.tap(find.text(Copy.openSettings));
    expect(settingsOpened, 1);
    controller.dispose();
  });

  testWidgets('視差効果を減らす設定なら、白さとぼかしを使わない', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(reduceMotion: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    source.ev = 14;
    await show(tester);
    await wait(tester, 3);
    expect(photo(tester).reduceMotion, isTrue);
    expect(find.byType(ImageFiltered), findsNothing);
    controller.dispose();
  });

  testWidgets('状態の変化をVoiceOverへ伝える', (tester) async {
    await show(tester);
    source.ev = 14;
    await wait(tester, 4);
    source.ev = 4;
    await wait(tester, 17);
    expect(tester.takeAnnouncements().map((a) => a.message), [
      Copy.announceOpening,
      Copy.announceOpen,
      Copy.announceFading,
      Copy.announceLocked,
    ]);
    controller.dispose();
  });

  testWidgets('閉じているあいだ、写真と一言は読み上げの対象にならない', (tester) async {
    final semantics = tester.ensureSemantics();
    await show(tester);
    expect(find.bySemanticsLabel(RegExp(Copy.locked)), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(Copy.caption)), findsNothing);

    source.ev = 14;
    await wait(tester, 5);
    expect(find.bySemanticsLabel(RegExp(Copy.locked)), findsNothing);
    expect(find.bySemanticsLabel(RegExp(Copy.caption)), findsOneWidget);
    semantics.dispose();
    controller.dispose();
  });

  testWidgets('文字を大きくしても、説明がはみ出さない', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.view.physicalSize = const Size(375, 667);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    source.access = LightAccess.denied;
    await show(tester);
    expect(tester.takeException(), isNull);
    controller.dispose();
  });
}
