import 'package:flutter/widgets.dart';
import 'package:hinata/ui/copy.dart';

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
            Semantics(
              button: true,
              child: GestureDetector(
                onTap: onOpenSettings,
                behavior: HitTestBehavior.opaque,
                child: const DecoratedBox(
                  decoration: ShapeDecoration(
                    shape: StadiumBorder(
                      side: BorderSide(color: Color(0xFFEDEAE4)),
                    ),
                  ),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                    child: Text(
                      Copy.openSettings,
                      style: TextStyle(color: Color(0xFFEDEAE4), fontSize: 17),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
