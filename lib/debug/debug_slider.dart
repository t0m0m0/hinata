import 'package:flutter/widgets.dart';

/// 計測用の簡単なスライダー。UI部品のパッケージを増やさないために持つ。
class DebugSlider extends StatelessWidget {
  /// [min] から [max] のあいだで [value] を動かす。
  const DebugSlider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    super.key,
  });

  /// 何の値か。
  final String label;

  /// 今の値。
  final double value;

  /// 最小値。
  final double min;

  /// 最大値。
  final double max;

  /// 動かしたときに、0.1刻みの新しい値を渡す。
  final ValueChanged<double> onChanged;

  void _moveTo(double x, double width) {
    final raw = min + (max - min) * (x / width).clamp(0, 1);
    onChanged((raw * 10).roundToDouble() / 10);
  }

  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox(width: 112, child: Text('$label ${value.toStringAsFixed(1)}')),
      Expanded(
        child: LayoutBuilder(
          builder: (context, box) {
            final width = box.maxWidth;
            final ratio = ((value - min) / (max - min)).clamp(0.0, 1.0);
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => _moveTo(d.localPosition.dx, width),
              onHorizontalDragUpdate: (d) => _moveTo(d.localPosition.dx, width),
              child: SizedBox(
                height: 40,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    const SizedBox(
                      height: 2,
                      width: double.infinity,
                      child: ColoredBox(color: Color(0x66FFFFFF)),
                    ),
                    Align(
                      alignment: Alignment(ratio * 2 - 1, 0),
                      child: const SizedBox.square(
                        dimension: 22,
                        child: DecoratedBox(
                          decoration: ShapeDecoration(
                            shape: CircleBorder(),
                            color: Color(0xFFFFFFFF),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    ],
  );
}
