/// 静的解析では表せない、このプロジェクト固有の規約。
library;

/// 規約違反1件。
class Violation {
  /// [path] の [line] 行目が [message] に反している。
  const Violation(this.path, this.line, this.message);

  /// 違反したファイル。
  final String path;

  /// 1から始まる行番号。
  final int line;

  /// 何に反したか。
  final String message;

  @override
  String toString() => '$path:$line  $message';
}

/// 層ごとに、importしてよい層。
const Map<String, Set<String>> _allowedLayers = {
  'gate': {'gate'},
  'light': {'gate', 'light'},
  'diary': {'diary'},
  'sound': {'sound'},
  'app': {'gate', 'light', 'diary', 'sound', 'app'},
  'ui': {'gate', 'light', 'diary', 'sound', 'app', 'ui'},
  'debug': {'gate', 'light', 'diary', 'sound', 'app', 'ui', 'debug'},
};

/// pubspec.yamlに書いてよいパッケージ。増やすときは理由をコメントで残す。
const Set<String> _allowedPackages = {
  'flutter',
  'flutter_lints',
  'flutter_test',
};

/// 画面に出してはいけない言葉（仕様「やらないこと」）。
const List<String> _bannedWords = [
  'いいね',
  'フォロワー',
  '閲覧数',
  'おすすめ',
  '連続記録',
  'バッジ',
  '歩数',
  'カロリー',
  'セロトニン',
  '健康',
  '太陽に向け',
  '太陽へ向け',
  '太陽を見て',
];

final RegExp _import = RegExp(r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''');
final RegExp _clock = RegExp(
  r'DateTime\.(?:now|timestamp)\(|\bStopwatch\b|\bTimer\b',
);
final RegExp _duration = RegExp(r'\bDuration\(');
final RegExp _suppression = RegExp(
  r'//\s*(?:ignore(?:_for_file)?:|swift-format-ignore)',
);
final RegExp _network = RegExp(
  r'\bHttpClient\b|\bWebSocket\b|\bSocket\b|\bURLSession\b|\bNWConnection\b'
  r'|https?://',
);
final RegExp _capture = RegExp(
  r'\bAVCapturePhotoOutput\b|\bAVCaptureMovieFileOutput\b|\bAVAssetWriter\b'
  r'|\bAVCaptureVideoPreviewLayer\b|\bPHPhotoLibrary\b'
  r'|\bUIImageWriteToSavedPhotosAlbum\b',
);

/// 映像を画像にする処理。「残す」を選んだ空の1枚だけに使う。
final RegExp _imageWriting = RegExp(
  r'\b(?:CIContext|CGImageDestination\w*|jpegData|pngData)\b'
  r'|\b(?:write)?(?:JPEG|PNG|HEIF)Representation\b',
);

/// 映像を画像にしてよい、ただ1つのファイル。
const String _imageWriter = 'ios/Runner/SkyCapture.swift';

/// [path]（リポジトリからの相対パス）の [content] を調べる。
List<Violation> checkFile(String path, String content) {
  final violations = <Violation>[];
  final lines = content.split('\n');
  final isPubspec = path == 'pubspec.yaml';
  if (isPubspec) return _checkPubspec(path, lines);

  final isDart = path.endsWith('.dart');
  final isSwift = path.endsWith('.swift');
  final isApp = path.startsWith('lib/') || path.startsWith('ios/Runner/');
  final layer = RegExp(r'^lib/(\w+)/').firstMatch(path)?.group(1);

  for (final (index, line) in lines.indexed) {
    void report(String message) =>
        violations.add(Violation(path, index + 1, message));
    final code = _withoutComment(line);

    if ((isDart || isSwift) && _suppression.hasMatch(line)) {
      report('検査の抑制コメントは使わない。指摘の原因を直す');
    }
    if (!isApp) continue;

    if (_bannedWords.any(code.contains)) {
      report('「やらないこと」に触れる言葉を使わない');
    }
    if ((isDart || isSwift) && _network.hasMatch(code)) {
      report('通信と外部リンクは入れない');
    }
    if (isSwift && _capture.hasMatch(code)) {
      report('映像の保存と表示はしない');
    }
    if (isSwift && path != _imageWriter && _imageWriting.hasMatch(code)) {
      report('映像を画像にするのは$_imageWriterだけにする');
    }
    if (!isDart) continue;

    if (path != 'lib/gate/gate_config.dart' && _duration.hasMatch(code)) {
      report('時間の数値はGateConfigにまとめる');
    }
    if (layer == 'gate' && _clock.hasMatch(code)) {
      report('gate層で時計を読まない。時刻は引数で受け取る');
    }
    final import = _import.firstMatch(line)?.group(1);
    if (import != null) {
      final problem = _checkImport(path, layer, import);
      if (problem != null) report(problem);
    }
  }
  return violations;
}

String? _checkImport(String path, String? layer, String import) {
  if (layer == 'gate' &&
      import != 'dart:math' &&
      !import.startsWith('package:hinata/gate/')) {
    return 'gate層は純粋なDartに保つ（使えるのはdart:mathとgate層のみ）';
  }
  final target = RegExp(r'^package:hinata/(\w+)/').firstMatch(import)?.group(1);
  if (target == null || layer == null) return null;
  final allowed = _allowedLayers[layer];
  if (allowed == null) return '未定義の層 $layer。tool/rules.dartに加える';
  return allowed.contains(target) ? null : '$layer層から$target層は使えない';
}

List<Violation> _checkPubspec(String path, List<String> lines) {
  final violations = <Violation>[];
  var inDependencies = false;
  for (final (index, line) in lines.indexed) {
    if (RegExp(r'^\S').hasMatch(line) && !line.startsWith('#')) {
      inDependencies = RegExp(
        r'^(dev_dependencies|dependencies|dependency_overrides):',
      ).hasMatch(line);
      continue;
    }
    final name = RegExp(r'^  (\w+):').firstMatch(line)?.group(1);
    if (inDependencies && name != null && !_allowedPackages.contains(name)) {
      violations.add(
        Violation(path, index + 1, '許可していないパッケージ $name。必要な理由を確認する'),
      );
    }
  }
  return violations;
}

/// 行末コメントを除く。URLの「//」は残す。
String _withoutComment(String line) {
  final match = RegExp(r'(^|[^:])//').firstMatch(line);
  return match == null ? line : line.substring(0, match.start);
}
