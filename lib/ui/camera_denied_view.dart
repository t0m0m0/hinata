import 'package:flutter/widgets.dart';
import 'package:hinata/ui/copy.dart';
import 'package:hinata/ui/pill_button.dart';

/// カメラを使えないときの説明。
class CameraDeniedView extends StatelessWidget {
  /// ボタンを押すと [onOpenSettings] を呼ぶ。
  const CameraDeniedView({required this.onOpenSettings, super.key});

  /// iPhoneの設定を開く処理。
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              Copy.cameraDenied,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(0xFFEDEAE4),
                fontSize: 17,
                height: 1.9,
              ),
            ),
            const SizedBox(height: 32),
            PillButton(label: Copy.openSettings, onTap: onOpenSettings),
          ],
        ),
      ),
    ),
  );
}
