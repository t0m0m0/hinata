import 'package:flutter/widgets.dart';

/// 丸みのある、枠だけのボタン。
class PillButton extends StatelessWidget {
  /// 押すと [onTap] を呼ぶ。
  const PillButton({required this.label, required this.onTap, super.key});

  /// 文字。
  final String label;

  /// 押したときの処理。
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: DecoratedBox(
        decoration: const ShapeDecoration(
          // 写真の上でも、外の光の中でも読めるように少し暗くする。
          color: Color(0x59000000),
          shape: StadiumBorder(side: BorderSide(color: Color(0xFFEDEAE4))),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 13),
          child: Text(
            label,
            style: const TextStyle(color: Color(0xFFFFFFFF), fontSize: 17),
          ),
        ),
      ),
    ),
  );
}
