import 'dart:io';

import 'package:hinata/diary/day.dart';
import 'package:hinata/diary/entry.dart';

/// 空と声の置き場所。
///
/// 「残す」を選ぶまでは下書きとして、記録とは別に置く。
abstract interface class DiaryStore {
  /// [day] の記録。なければnull。
  Future<Entry?> entryOn(Day day);

  /// [day] より前の、いちばん新しい記録。なければnull。
  Future<Entry?> latestBefore(Day day);

  /// [day] の下書き。声がなければ空とみなし、別の日の下書きとともに消す。
  Future<Entry?> draftOn(Day day);

  /// 下書きの空を書き込む場所。
  Future<String> draftSkyPath(Day day);

  /// 録音中の声を書き込む場所。
  Future<String> recordingPath(Day day);

  /// 録り終えた声を、下書きの声にする。前の下書きの声は置き換わる。
  Future<String> acceptRecording(Day day);

  /// 録音を捨てる。下書きの声は残す。
  Future<void> discardRecording(Day day);

  /// 下書きの声だけを捨てる。
  Future<void> discardDraftVoice(Day day);

  /// [day] の下書きをすべて捨てる。
  Future<void> discardDraft(Day day);

  /// [entry] を残し、下書きを片付ける。同じ日の記録は置き換わる。
  Future<Entry> save(Entry entry);

  /// [day] の記録を消す。元には戻せない。
  Future<void> delete(Day day);

  /// 音量の案内を見たことがあるか。
  Future<bool> hasSeenGuide();

  /// 音量の案内を見たと覚える。
  Future<void> markGuideSeen();
}

/// 記録を置くフォルダ。
typedef DiaryFolders = ({String entries, String drafts});

/// 空と声を端末内のファイルとして残す。
///
/// 1日を1つのフォルダにし、ファイルがあるかどうかだけで中身を表す。
class FileDiaryStore implements DiaryStore {
  /// [folders] は、最初に使うときに一度だけ呼ばれる。
  FileDiaryStore(this._folders);

  static const _sky = 'sky.jpg';
  static const _voice = 'voice.m4a';
  static const _recording = 'recording.m4a';
  static const _guided = 'guided';
  static const _saving = '.saving';
  static const _oldPrefix = '.old-';

  final Future<DiaryFolders> Function() _folders;
  late final Future<DiaryFolders> _ready = _open();

  Future<DiaryFolders> _open() async {
    final folders = await _folders();
    await Directory(folders.entries).create(recursive: true);
    await Directory(folders.drafts).create(recursive: true);
    await _recover(Directory(folders.entries));
    return folders;
  }

  /// 保存の途中でアプリが終わっていたら、壊れていない状態へ戻す。
  Future<void> _recover(Directory entries) async {
    await _delete(Directory('${entries.path}/$_saving'));
    for (final name in await _names(entries)) {
      if (!name.startsWith(_oldPrefix)) continue;
      final old = Directory('${entries.path}/$name');
      final current = Directory(
        '${entries.path}/${name.substring(_oldPrefix.length)}',
      );
      if (await current.exists()) {
        await _delete(old);
      } else {
        await old.rename(current.path);
      }
    }
  }

  @override
  Future<Entry?> entryOn(Day day) async => _read(day, (await _ready).entries);

  @override
  Future<Entry?> latestBefore(Day day) async {
    final entries = (await _ready).entries;
    final days = [
      for (final name in await _names(Directory(entries)))
        if (Day.tryParse(name) case final Day past when past.isBefore(day))
          past,
    ]..sort((a, b) => b.key.compareTo(a.key));
    for (final past in days) {
      final entry = await _read(past, entries);
      if (entry != null) return entry;
    }
    return null;
  }

  @override
  Future<Entry?> draftOn(Day day) async {
    final drafts = Directory((await _ready).drafts);
    final draft = await _read(day, drafts.path);
    final isKept = draft?.voicePath != null;
    for (final name in await _names(drafts)) {
      if (isKept && name == day.key) continue;
      await _delete(Directory('${drafts.path}/$name'));
    }
    return isKept ? draft : null;
  }

  @override
  Future<String> draftSkyPath(Day day) => _draftPath(day, _sky);

  @override
  Future<String> recordingPath(Day day) => _draftPath(day, _recording);

  @override
  Future<String> acceptRecording(Day day) async {
    final voice = await _draftPath(day, _voice);
    await File(await recordingPath(day)).rename(voice);
    return voice;
  }

  @override
  Future<void> discardRecording(Day day) async =>
      _delete(File(await recordingPath(day)));

  @override
  Future<void> discardDraftVoice(Day day) async =>
      _delete(File(await _draftPath(day, _voice)));

  @override
  Future<void> discardDraft(Day day) async =>
      _delete(Directory('${(await _ready).drafts}/${day.key}'));

  @override
  Future<Entry> save(Entry entry) async {
    final entries = (await _ready).entries;
    final key = entry.day.key;
    final saving = Directory('$entries/$_saving');
    final current = Directory('$entries/$key');
    final old = Directory('$entries/$_oldPrefix$key');

    await _delete(saving);
    await saving.create();
    if (entry.skyPath case final path?) {
      await File(path).copy('${saving.path}/$_sky');
    }
    if (entry.voicePath case final path?) {
      await File(path).copy('${saving.path}/$_voice');
    }
    // 途中で終わっても前の記録を失わないように、名前の付け替えで入れ替える。
    if (await current.exists()) await current.rename(old.path);
    await saving.rename(current.path);
    await _delete(old);
    await discardDraft(entry.day);
    return (await _read(entry.day, entries))!;
  }

  @override
  Future<void> delete(Day day) async =>
      _delete(Directory('${(await _ready).entries}/${day.key}'));

  @override
  Future<bool> hasSeenGuide() async =>
      File('${(await _ready).entries}/$_guided').exists();

  @override
  Future<void> markGuideSeen() async =>
      File('${(await _ready).entries}/$_guided').create();

  Future<String> _draftPath(Day day, String name) async {
    final folder = Directory('${(await _ready).drafts}/${day.key}');
    await folder.create(recursive: true);
    return '${folder.path}/$name';
  }

  static Future<Entry?> _read(Day day, String root) async {
    Future<String?> find(String name) async {
      final file = File('$root/${day.key}/$name');
      return await file.exists() ? file.path : null;
    }

    final entry = Entry(
      day: day,
      skyPath: await find(_sky),
      voicePath: await find(_voice),
    );
    return entry.isEmpty ? null : entry;
  }

  static Future<List<String>> _names(Directory folder) =>
      folder.list().map((e) => e.path.split('/').last).toList();

  static Future<void> _delete(FileSystemEntity entity) async {
    if (await entity.exists()) await entity.delete(recursive: true);
  }
}
