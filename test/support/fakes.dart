import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hinata/app/day_controller.dart';
import 'package:hinata/app/gate_controller.dart';
import 'package:hinata/diary/day.dart';
import 'package:hinata/diary/diary_store.dart';
import 'package:hinata/diary/entry.dart';
import 'package:hinata/light/fake_light_source.dart';
import 'package:hinata/light/sky_camera.dart';
import 'package:hinata/sound/voice_deck.dart';

/// ファイルを使わない保存先。
class MemoryDiaryStore implements DiaryStore {
  final Map<Day, Entry> entries = {};
  Entry? draft;
  bool isGuideSeen = true;
  int discardedDrafts = 0;
  Exception? failure;

  @override
  Future<Entry?> entryOn(Day day) async => entries[day];

  @override
  Future<Entry?> latestBefore(Day day) async {
    final days = entries.keys.where((d) => d.isBefore(day)).toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    return days.isEmpty ? null : entries[days.last];
  }

  @override
  Future<Entry?> draftOn(Day day) async => draft?.day == day ? draft : null;

  @override
  Future<String> draftSkyPath(Day day) async => 'draft-sky';

  @override
  Future<String> recordingPath(Day day) async => 'recording';

  @override
  Future<String> acceptRecording(Day day) async {
    draft = Entry(day: day, skyPath: 'draft-sky', voicePath: 'draft-voice');
    return 'draft-voice';
  }

  @override
  Future<void> discardRecording(Day day) async {}

  @override
  Future<void> discardDraftVoice(Day day) async => draft = null;

  @override
  Future<void> discardDraft(Day day) async {
    draft = null;
    discardedDrafts++;
  }

  @override
  Future<Entry> save(Entry entry) async {
    if (failure case final failure?) throw failure;
    draft = null;
    return entries[entry.day] = entry;
  }

  @override
  Future<void> delete(Day day) async => entries.remove(day);

  @override
  Future<bool> hasSeenGuide() async => isGuideSeen;

  @override
  Future<void> markGuideSeen() async => isGuideSeen = true;
}

/// 音を出さないデッキ。
class FakeVoiceDeck implements VoiceDeck {
  final StreamController<VoiceEvent> _events = StreamController.broadcast(
    sync: true,
  );
  final List<String> calls = [];
  bool headphones = true;
  MicAccess mic = MicAccess.granted;
  MicAccess answer = MicAccess.granted;

  void emit(VoiceEvent event) => _events.add(event);

  @override
  Stream<VoiceEvent> get events => _events.stream;

  @override
  Future<bool> hasHeadphones() async => headphones;

  @override
  Future<void> play(String path, {required String title}) async {
    calls.add('play $path');
    emit(VoiceEvent.playing);
  }

  @override
  Future<void> pause() async => emit(VoiceEvent.paused);

  @override
  Future<void> resume() async => emit(VoiceEvent.playing);

  @override
  Future<void> stop() async => calls.add('stop');

  @override
  Future<MicAccess> micAccess() async => mic;

  @override
  Future<MicAccess> requestMic() async => mic = answer;

  @override
  Future<void> startRecording(String path, {required Duration limit}) async =>
      calls.add('record $path');

  @override
  Future<void> stopRecording() async => calls.add('stopRecording');
}

/// 撮ったことにするカメラ。
class FakeSkyCamera implements SkyCamera {
  int taken = 0;
  bool isWorking = true;

  @override
  Future<bool> capture(String path) async {
    taken++;
    return isWorking;
  }
}

/// 1日の流れを動かすのに要るものをまとめる。時刻はtestWidgetsの擬似時計。
class World {
  World(this.tester, {double ev = 5}) : light = FakeLightSource(ev: ev) {
    final binding = tester.binding;
    final start = binding.clock.now();
    day = DayController(
      gate: GateController(
        source: light,
        now: () => binding.clock.now().difference(start),
      ),
      store: store,
      deck: deck,
      camera: camera,
      clock: () => binding.clock.now().add(shift),
    );
    addTearDown(() {
      day.gate.enterBackground();
      day.dispose();
      day.gate.dispose();
    });
  }

  final WidgetTester tester;
  final FakeLightSource light;
  final MemoryDiaryStore store = MemoryDiaryStore();
  final FakeVoiceDeck deck = FakeVoiceDeck();
  final FakeSkyCamera camera = FakeSkyCamera();
  late final DayController day;

  /// 時計をずらす分。日付をまたぐときに使う。
  Duration shift = Duration.zero;

  Day get today => Day.of(tester.binding.clock.now().add(shift));

  /// [days] 日前の記録を加える。
  void addPast(int days, {bool voice = true}) {
    final past = Day.of(
      tester.binding.clock.now().subtract(Duration(days: days)),
    );
    store.entries[past] = Entry(
      day: past,
      skyPath: 'sky-$days',
      voicePath: voice ? 'voice-$days' : null,
    );
  }

  /// 空へかざして開く。
  Future<void> open() async {
    light.ev = 14;
    await day.enterForeground();
    await wait(2);
  }

  /// [seconds] 秒のあいだ、録音ボタンを押す。
  Future<void> record(num seconds) async {
    await day.startRecording();
    await wait(seconds);
    await day.finishRecording();
  }

  /// 1コマずつ [seconds] 秒進める。
  Future<void> wait(num seconds) async {
    for (var i = 0; i < seconds * 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }
}
