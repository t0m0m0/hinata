import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hinata/app/day_controller.dart';
import 'package:hinata/debug/debug_light_source.dart';
import 'package:hinata/debug/debug_overlay.dart';
import 'package:hinata/gate/light_gate.dart';
import 'package:hinata/light/light_source.dart';
import 'package:hinata/main.dart';
import 'package:hinata/sound/voice_deck.dart';
import 'package:hinata/ui/copy.dart';
import 'package:hinata/ui/developing_photo.dart';
import 'package:hinata/ui/hinata_screen.dart';
import 'package:hinata/ui/record_button.dart';

import '../support/fakes.dart';

void main() {
  var settingsOpened = 0;

  Future<void> show(World world, {bool withOverlay = false}) async {
    settingsOpened = 0;
    final tester = world.tester;
    addTearDown(() {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    });
    final screen = HinataScreen(
      day: world.day,
      onOpenSettings: () => settingsOpened++,
    );
    await tester.pumpWidget(
      HinataApp(
        home: withOverlay
            ? DebugOverlay(
                controller: world.day.gate,
                source: DebugLightSource(real: world.light),
                child: screen,
              )
            : screen,
      ),
    );
    await tester.pump();
  }

  DevelopingPhoto photo(WidgetTester tester) =>
      tester.widget(find.byType(DevelopingPhoto));

  /// 画面を外してから終える。画面が制御を見ている途中で破棄しないため。
  Future<void> close(WidgetTester tester) =>
      tester.pumpWidget(const SizedBox());

  testWidgets('暗い場所では、文言と太陽の注意書きだけが見える', (tester) async {
    final world = World(tester);
    await show(world);
    await world.wait(2);
    expect(find.text(Copy.locked), findsOneWidget);
    expect(find.text(Copy.sunCaution), findsOneWidget);
    expect(photo(tester).glow, 0);
    await close(tester);
  });

  testWidgets('閉じているあいだは、見えないボタンに触れても何も起きない', (tester) async {
    final world = World(tester);
    await show(world);
    await world.wait(1);
    await tester.tap(find.byType(RecordButton), warnIfMissed: false);
    expect(world.deck.calls, isEmpty);
    await close(tester);
  });

  testWidgets('かざすと写真が現像され、暗くなると薄れて閉じる', (tester) async {
    final world = World(tester);
    await show(world);
    world.light.ev = 14;
    await world.wait(6);
    expect(world.day.gate.state, GateState.open);
    expect(photo(tester).glow, 1);
    expect(photo(tester).develop, 1);

    world.light.ev = 4;
    await world.wait(12.5);
    expect(world.day.gate.state, GateState.fading);
    expect(photo(tester).glow, inExclusiveRange(0, 1));
    await world.wait(3);
    expect(world.day.gate.state, GateState.locked);
    expect(photo(tester).glow, 0);
    await close(tester);
  });

  testWidgets('通知センターが重なっても閉じず、背面に回ると閉じる', (tester) async {
    final world = World(tester, ev: 14);
    await show(world);
    await world.wait(3);
    final binding = tester.binding;
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    expect(world.day.gate.state, GateState.open);
    expect(world.light.isActive, isTrue);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    expect(world.day.gate.state, GateState.locked);
    expect(world.light.isActive, isFalse);
    await close(tester);
  });

  testWidgets('カメラを断られたら、理由と設定を開くボタンを出す', (tester) async {
    final world = World(tester);
    world.light.access = LightAccess.denied;
    await show(world);
    expect(find.text(Copy.cameraDenied), findsOneWidget);
    await tester.tap(find.text(Copy.openSettings));
    expect(settingsOpened, 1);
    await close(tester);
  });

  testWidgets('視差効果を減らす設定なら、白さとぼかしを使わない', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(reduceMotion: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final world = World(tester, ev: 14);
    await show(world);
    await world.wait(3);
    expect(photo(tester).reduceMotion, isTrue);
    expect(find.byType(ImageFiltered), findsNothing);
    await close(tester);
  });

  testWidgets('状態の変化をVoiceOverへ伝える', (tester) async {
    final world = World(tester);
    await show(world);
    world.light.ev = 14;
    await world.wait(4);
    world.light.ev = 4;
    await world.wait(17);
    expect(tester.takeAnnouncements().map((a) => a.message), [
      Copy.announceOpening,
      Copy.announceOpen,
      Copy.announceFading,
      Copy.announceLocked,
    ]);
    await close(tester);
  });

  testWidgets('閉じているあいだ、開いた後の言葉は読み上げの対象にならない', (tester) async {
    final semantics = tester.ensureSemantics();
    final world = World(tester);
    await show(world);
    expect(find.bySemanticsLabel(RegExp(Copy.locked)), findsOneWidget);
    expect(find.bySemanticsLabel(Copy.recordButton), findsNothing);

    world.light.ev = 14;
    await world.wait(5);
    expect(find.bySemanticsLabel(RegExp(Copy.locked)), findsNothing);
    expect(find.bySemanticsLabel(Copy.recordButton), findsOneWidget);
    semantics.dispose();
    await close(tester);
  });

  testWidgets('聴いて、録って、残すまでを画面から行える', (tester) async {
    final world = World(tester, ev: 14)..addPast(1);
    await show(world);
    await world.wait(5);
    expect(find.text(Copy.playing), findsOneWidget);
    expect(find.byType(RecordButton), findsNothing);
    await tester.tap(find.text(Copy.pause));
    await tester.pump();
    await tester.tap(find.text(Copy.stop));
    await tester.pump();
    expect(find.text(Copy.yesterday), findsOneWidget);

    final button = find.byType(RecordButton);
    final before = tester.getCenter(button);
    final finger = await tester.startGesture(before);
    await world.wait(3);
    expect(find.text(Copy.recording), findsOneWidget);
    expect(tester.getCenter(button), before, reason: '指の下で動かない');
    await finger.up();
    await world.wait(0.1);
    expect(find.text(Copy.reviewing), findsOneWidget);

    await tester.tap(find.text(Copy.keep));
    await world.wait(0.1);
    expect(find.text(Copy.done), findsOneWidget);
    expect(world.store.entries[world.today]!.voicePath, isNotNull);
    await close(tester);
  });

  testWidgets('消すボタンは、2回押して初めて消す', (tester) async {
    final world = World(tester, ev: 14)..addPast(0);
    await show(world);
    await world.wait(5);
    await tester.tap(find.text(Copy.delete));
    await tester.pump();
    expect(world.store.entries, isNotEmpty);
    await tester.tap(find.text(Copy.confirmDelete));
    await world.wait(0.1);
    expect(world.store.entries, isEmpty);
    await close(tester);
  });

  testWidgets('録音中の長押しで、計測の表示に切り替わらない', (tester) async {
    final world = World(tester, ev: 14);
    await show(world, withOverlay: true);
    await world.wait(5);
    final finger = await tester.startGesture(
      tester.getCenter(find.byType(RecordButton)),
    );
    await world.wait(3);
    expect(world.day.step, DayStep.recording);
    expect(find.textContaining('sceneEv'), findsNothing);
    await finger.up();
    await world.wait(0.1);
    await close(tester);
  });

  testWidgets('VoiceOverでは、押し続けなくても録れる', (tester) async {
    final semantics = tester.ensureSemantics();
    final world = World(tester, ev: 14);
    await show(world);
    await world.wait(5);
    final button = find.semantics.byLabel(Copy.recordButton);
    tester.semantics.tap(button);
    await world.wait(2);
    expect(world.day.step, DayStep.recording);
    tester.semantics.tap(button);
    await world.wait(0.1);
    expect(world.day.step, DayStep.reviewing);
    semantics.dispose();
    await close(tester);
  });

  testWidgets('文字を大きくしても、どの場面でもはみ出さない', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.view.physicalSize = const Size(375, 667);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final world = World(tester, ev: 14)..addPast(1);
    world.store.isGuideSeen = false;
    await show(world);
    await world.wait(5);
    await world.day.listen();
    await tester.pump();
    world.deck.emit(VoiceEvent.paused);
    await tester.pump();
    await world.day.stopListening();
    await world.record(3);
    await tester.pump();
    await world.day.keep();
    await tester.pump();
    expect(tester.takeException(), isNull);
    await close(tester);
  });
}
