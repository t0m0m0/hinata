import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hinata/app/day_controller.dart';
import 'package:hinata/gate/light_gate.dart';
import 'package:hinata/sound/voice_deck.dart';

import '../support/fakes.dart';

void main() {
  group('聴く', () {
    testWidgets('イヤホンがあれば、前回の声が自動で流れ、カメラは止まる', (tester) async {
      final world = World(tester)
        ..addPast(1)
        ..addPast(3);
      await world.open();
      expect(world.deck.calls, ['play voice-1']);
      expect(world.day.step, DayStep.playing);
      expect(world.light.isActive, isFalse);
    });

    testWidgets('イヤホンがなければ、押すまで流れない', (tester) async {
      final world = World(tester)..addPast(1);
      world.deck.headphones = false;
      await world.open();
      expect(world.day.step, DayStep.ready);
      await world.day.listen();
      expect(world.day.step, DayStep.playing);
    });

    testWidgets('初回は音量の案内を見せ、自動では流さない', (tester) async {
      final world = World(tester)..addPast(1);
      world.store.isGuideSeen = false;
      await world.open();
      expect(world.day.needsGuide, isTrue);
      expect(world.deck.calls, isEmpty);
      await world.day.listen();
      expect(world.store.isGuideSeen, isTrue);
    });

    testWidgets('背面に回っても流れ続け、終わると閉じる', (tester) async {
      final world = World(tester)..addPast(1);
      await world.open();
      world.day.enterBackground();
      await world.wait(20);
      expect(world.day.gate.state, GateState.open);
      world.deck.emit(VoiceEvent.finished);
      expect(world.day.gate.state, GateState.locked);
      expect(world.light.isActive, isFalse);
    });

    testWidgets('前面で終わると開いたままで、また明るさを測る', (tester) async {
      final world = World(tester)..addPast(1);
      await world.open();
      world.deck.emit(VoiceEvent.finished);
      await world.wait(15);
      expect(world.day.gate.state, GateState.open);
      expect(world.day.step, DayStep.ready);
      expect(world.light.isActive, isTrue);
    });

    testWidgets('止めたまま長く背面にいると、戻ったとき閉じている', (tester) async {
      final world = World(tester)..addPast(1);
      await world.open();
      world.day.enterBackground();
      world.deck.emit(VoiceEvent.paused);
      world.light.ev = 4;

      world.shift = const Duration(minutes: 5);
      await world.day.enterForeground();
      expect(world.day.step, DayStep.paused);

      world.day.enterBackground();
      world.shift = const Duration(minutes: 11);
      await world.day.enterForeground();
      expect(world.day.gate.state, GateState.locked);
      expect(world.deck.calls.last, 'stop');
    });

    testWidgets('同じ日に開き直しても、自動では二度流れない', (tester) async {
      final world = World(tester)..addPast(1);
      await world.open();
      world.deck.emit(VoiceEvent.finished);
      world.day.enterBackground();
      await world.open();
      expect(world.deck.calls, hasLength(1));
    });
  });

  group('録る', () {
    testWidgets('録って残すと、空と声が今日の分になる', (tester) async {
      final world = World(tester);
      await world.open();
      await world.record(3);
      expect(world.day.step, DayStep.reviewing);
      expect(world.store.entries, isEmpty);

      await world.day.keep();
      final entry = world.store.entries[world.today]!;
      expect((entry.skyPath, entry.voicePath), ('draft-sky', 'draft-voice'));
      expect(world.day.step, DayStep.done);
    });

    testWidgets('録っているあいだは、暗くても閉じない', (tester) async {
      final world = World(tester);
      await world.open();
      world.light.ev = 2;
      await world.day.startRecording();
      await world.wait(18);
      expect(world.day.step, DayStep.recording);
      expect(world.day.gate.state, GateState.open);
      await world.day.finishRecording();
    });

    testWidgets('最長時間に達すると、指を離さなくても終わる', (tester) async {
      final world = World(tester);
      await world.open();
      await world.day.startRecording();
      await world.wait(20);
      world.deck.emit(VoiceEvent.recorded);
      await world.wait(0.1);
      expect(world.day.step, DayStep.reviewing);
      await world.day.finishRecording();
      expect(world.day.step, DayStep.reviewing);
    });

    testWidgets('短すぎる録音は捨てて知らせる', (tester) async {
      final world = World(tester);
      await world.open();
      await world.record(0.2);
      expect(world.day.step, DayStep.ready);
      expect(world.day.notice, DayNotice.tooShort);
    });

    testWidgets('録音中に背面へ回ると閉じるが、声は下書きに残る', (tester) async {
      final world = World(tester);
      await world.open();
      await world.day.startRecording();
      await world.wait(3);
      world.day.enterBackground();
      expect(world.day.gate.state, GateState.locked);
      await world.wait(0.1);
      expect(world.deck.calls.last, 'stopRecording');

      await world.open();
      expect(world.day.step, DayStep.reviewing);
    });

    testWidgets('初めてのときはマイクを尋ね、次に押すと録れる', (tester) async {
      final world = World(tester);
      world.deck.mic = MicAccess.undetermined;
      await world.open();
      await world.day.startRecording();
      expect(world.day.notice, DayNotice.micReady);
      expect(world.deck.calls, isEmpty);
      await world.record(3);
      expect(world.day.step, DayStep.reviewing);
    });

    testWidgets('マイクを断っても、空だけで残せる', (tester) async {
      final world = World(tester);
      world.deck.mic = MicAccess.denied;
      await world.open();
      await world.day.startRecording();
      expect(world.day.notice, DayNotice.micDenied);
      expect(world.day.canKeepSkyOnly, isTrue);
      await world.day.keep();
      final entry = world.store.entries[world.today]!;
      expect((entry.skyPath, entry.voicePath), ('draft-sky', null));
    });

    testWidgets('残せなければ、下書きを失わずに知らせる', (tester) async {
      final world = World(tester);
      await world.open();
      await world.record(3);
      world.store.failure = const FileSystemException('空き容量がない');
      await world.day.keep();
      expect(world.day.notice, DayNotice.storageFailed);
      expect(world.day.step, DayStep.reviewing);
      world.store.failure = null;
      await world.day.keep();
      expect(world.day.step, DayStep.done);
    });
  });

  group('空の写真', () {
    testWidgets('残さずに閉じると消える', (tester) async {
      final world = World(tester);
      await world.open();
      expect(world.camera.taken, 1);
      world.day.enterBackground();
      await world.wait(0.1);
      expect(world.store.discardedDrafts, 1);
      expect(world.store.entries, isEmpty);
    });

    testWidgets('撮れなくても、声は残せる', (tester) async {
      final world = World(tester);
      world.camera.isWorking = false;
      await world.open();
      expect(world.day.canKeepSkyOnly, isFalse);
      await world.record(3);
      await world.day.keep();
      expect(world.day.step, DayStep.done);
    });

    testWidgets('薄れてから開いた状態へ戻っても、撮り直さない', (tester) async {
      final world = World(tester);
      await world.open();
      world.light.ev = 4;
      await world.wait(12);
      expect(world.day.gate.state, GateState.fading);
      world.light.ev = 14;
      await world.wait(1);
      expect(world.day.gate.state, GateState.open);
      expect(world.camera.taken, 1);
    });
  });

  group('同じ日にもう一度', () {
    testWidgets('今日の分を見せ、撮影も再生もしない', (tester) async {
      final world = World(tester)..addPast(1);
      world.addPast(0);
      await world.open();
      expect(world.day.step, DayStep.done);
      expect(world.day.skyPath, 'sky-0');
      expect(world.camera.taken, 0);
      expect(world.deck.calls, isEmpty);
    });

    testWidgets('録り直すと声だけが替わり、空は最初のまま', (tester) async {
      final world = World(tester)..addPast(0);
      await world.open();
      await world.record(3);
      await world.day.keep();
      final entry = world.store.entries[world.today]!;
      expect((entry.skyPath, entry.voicePath), ('sky-0', 'draft-voice'));
    });

    testWidgets('消すと、まだ残していない状態に戻る', (tester) async {
      final world = World(tester)..addPast(0);
      await world.open();
      await world.day.deleteToday();
      expect(world.store.entries, isEmpty);
      expect(world.day.step, DayStep.ready);
    });
  });

  testWidgets('翌日になると、残した声が前回の声として流れる', (tester) async {
    final world = World(tester);
    await world.open();
    await world.record(3);
    await world.day.keep();
    world.day.enterBackground();

    world.shift = const Duration(days: 1);
    await world.open();
    expect(world.day.isPreviousYesterday, isTrue);
    expect(world.deck.calls.last, 'play draft-voice');
  });
}
