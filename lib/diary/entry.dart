import 'package:hinata/diary/day.dart';

/// 1日分の空と声。どちらか片方だけのこともある。
class Entry {
  /// [skyPath] と [voicePath] は、端末内のファイルの場所。
  const Entry({required this.day, this.skyPath, this.voicePath});

  /// いつの記録か。
  final Day day;

  /// 空の写真。
  final String? skyPath;

  /// 声。
  final String? voicePath;

  /// 何も入っていないか。
  bool get isEmpty => skyPath == null && voicePath == null;
}
