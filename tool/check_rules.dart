import 'dart:io';

import 'rules.dart';

/// プロジェクト固有の規約を全ファイルで調べ、違反があれば1で終わる。
void main() {
  final files = <File>[
    File('pubspec.yaml'),
    File('ios/Runner/Info.plist'),
    for (final root in ['lib', 'test', 'tool', 'ios/Runner'])
      if (Directory(root).existsSync())
        ...Directory(root)
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => RegExp(r'\.(dart|swift)$').hasMatch(f.path)),
  ];
  final violations = [
    for (final file in files) ...checkFile(file.path, file.readAsStringSync()),
  ];
  if (violations.isEmpty) return;
  violations.forEach(stderr.writeln);
  exitCode = 1;
}
