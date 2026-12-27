import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hinata/diary/day.dart';
import 'package:hinata/diary/diary_store.dart';
import 'package:hinata/diary/entry.dart';

void main() {
  late Directory root;
  late FileDiaryStore store;
  final day = Day.of(DateTime(2026, 3, 1, 7));
  final eve = Day.of(DateTime(2026, 2, 28));

  FileDiaryStore openStore() => FileDiaryStore(
    () async => (entries: '${root.path}/entries', drafts: '${root.path}/tmp'),
  );

  setUp(() async {
    root = await Directory.systemTemp.createTemp('hinata');
    store = openStore();
  });
  tearDown(() => root.delete(recursive: true));

  Future<Entry> draft(Day day, {String voice = 'v', String? sky = 's'}) async {
    await File(await store.recordingPath(day)).writeAsString(voice);
    final voicePath = await store.acceptRecording(day);
    String? skyPath;
    if (sky != null) {
      skyPath = await store.draftSkyPath(day);
      await File(skyPath).writeAsString(sky);
    }
    return Entry(day: day, skyPath: skyPath, voicePath: voicePath);
  }

  test('日付は時刻によらず、月をまたいでも昨日が分かる', () {
    expect(Day.of(DateTime(2026, 3, 1, 23, 59)), day);
    expect(eve.isYesterdayOf(day), isTrue);
    expect(Day.of(DateTime(2026, 2, 27)).isYesterdayOf(day), isFalse);
    expect(Day.tryParse('2026-03-01'), day);
    expect(Day.tryParse('2026-02-30'), isNull);
    expect(Day.tryParse('.saving'), isNull);
  });

  test('残すと、開き直しても読め、下書きは消える', () async {
    await store.save(await draft(day));
    final entry = await openStore().entryOn(day);
    expect(await File(entry!.voicePath!).readAsString(), 'v');
    expect(await File(entry.skyPath!).readAsString(), 's');
    expect(await store.draftOn(day), isNull);
  });

  test('録り直すと声だけが置き換わり、空は残る', () async {
    final first = await store.save(await draft(day));
    final redo = await draft(day, voice: 'v2', sky: null);
    final entry = await store.save(
      Entry(day: day, skyPath: first.skyPath, voicePath: redo.voicePath),
    );
    expect(await File(entry.voicePath!).readAsString(), 'v2');
    expect(await File(entry.skyPath!).readAsString(), 's');
  });

  test('前回は、今日より前のいちばん新しい記録になる', () async {
    expect(await store.latestBefore(day), isNull);
    final old = Day.of(DateTime(2026, 1, 5));
    for (final past in [old, eve, day]) {
      await store.save(await draft(past));
    }
    expect((await store.latestBefore(day))!.day, eve);
    await store.delete(eve);
    expect((await store.latestBefore(day))!.day, old);
  });

  test('声のある下書きは、アプリが終わっても当日中は残る', () async {
    await draft(day);
    expect((await openStore().draftOn(day))!.voicePath, isNotNull);
    expect(await store.draftOn(Day.of(DateTime(2026, 3, 2))), isNull);
    expect(await store.draftOn(day), isNull);
  });

  test('声のない下書きは、写真を残さず消す', () async {
    final sky = File(await store.draftSkyPath(day));
    await sky.writeAsString('s');
    expect(await store.draftOn(day), isNull);
    expect(await sky.exists(), isFalse);
  });

  test('保存の途中で終わっても、前の記録を失わない', () async {
    await store.save(await draft(day));
    final entries = '${root.path}/entries';
    await Directory('$entries/${day.key}').rename('$entries/.old-${day.key}');
    await Directory('$entries/.saving').create();

    final entry = await openStore().entryOn(day);
    expect(await File(entry!.voicePath!).readAsString(), 'v');
    expect(await Directory('$entries/.saving').exists(), isFalse);
  });

  test('音量の案内を見たことを覚える', () async {
    expect(await store.hasSeenGuide(), isFalse);
    await store.markGuideSeen();
    expect(await openStore().hasSeenGuide(), isTrue);
  });
}
