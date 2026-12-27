import 'package:flutter_test/flutter_test.dart';

import '../../tool/rules.dart';

void main() {
  void rejects(String name, String path, String content) {
    test('$nameを見つける', () {
      expect(checkFile(path, content), hasLength(1));
    });
  }

  void accepts(String name, String path, String content) {
    test('$nameは通す', () {
      expect(checkFile(path, content), isEmpty);
    });
  }

  // 検査そのものがこのファイルに反応しないよう、語を分けて書く。
  const suppression =
      '// ign'
      'ore: avoid_print';

  rejects(
    'gate層からのFlutter利用',
    'lib/gate/a.dart',
    "import 'package:flutter/widgets.dart';",
  );
  rejects('gate層での時計', 'lib/gate/a.dart', 'final now = DateTime.now();');
  rejects(
    '下の層から上の層への依存',
    'lib/light/a.dart',
    "import 'package:hinata/ui/hinata_screen.dart';",
  );
  rejects('散らばった時間の数値', 'lib/ui/a.dart', 'const Duration(seconds: 1);');
  rejects('検査の抑制', 'test/a.dart', suppression);
  rejects('通信', 'lib/app/a.dart', 'final c = HttpClient();');
  rejects('外部リンク', 'lib/ui/a.dart', "const u = 'https://example.com';");
  rejects('写真の保存', 'ios/Runner/A.swift', 'let o = AVCapturePhotoOutput()');
  rejects('健康効果の文言', 'lib/ui/a.dart', "const t = 'セロトニンが増えます';");
  rejects(
    '許可していないパッケージ',
    'pubspec.yaml',
    'dependencies:\n  flutter:\n    sdk: flutter\n  http: ^1.0.0',
  );

  accepts(
    'GateConfigの時間',
    'lib/gate/gate_config.dart',
    'const Duration(seconds: 1);',
  );
  accepts('コメント内の言葉', 'lib/ui/a.dart', '// 連続記録は出さない');
  accepts('太陽への注意書き', 'lib/ui/a.dart', "const t = '太陽は直接見ないでください';");
  accepts(
    '上の層から下の層への依存',
    'lib/ui/a.dart',
    "import 'package:hinata/gate/light_gate.dart';",
  );
}
