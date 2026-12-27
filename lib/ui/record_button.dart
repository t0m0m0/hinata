import 'dart:async';
import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:hinata/ui/copy.dart';

/// 押しているあいだだけ録るボタン。まわりの輪が、残り時間の目安になる。
class RecordButton extends StatelessWidget {
  /// 押すと [onStart]、離すと [onFinish] を呼ぶ。
  const RecordButton({
    required this.isRecording,
    required this.limit,
    required this.onStart,
    required this.onFinish,
    super.key,
  });

  /// 録音しているか。
  final bool isRecording;

  /// 録音の最長時間。
  final Duration limit;

  /// 録り始める。
  final Future<void> Function() onStart;

  /// 録り終える。
  final Future<void> Function() onFinish;

  static const _size = 84.0;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: Copy.recordButton,
    hint: Copy.recordHint,
    onTap: () => unawaited(isRecording ? onFinish() : onStart()),
    child: RawGestureDetector(
      // 長押しを他の操作（計測の表示など）に取られると、録音が途切れる。
      gestures: {
        EagerGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
              EagerGestureRecognizer.new,
              (_) {},
            ),
      },
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) => unawaited(onStart()),
        onPointerUp: (_) => unawaited(onFinish()),
        onPointerCancel: (_) => unawaited(onFinish()),
        child: TweenAnimationBuilder<double>(
          key: ValueKey(isRecording),
          tween: Tween(begin: 0, end: isRecording ? 1 : 0),
          duration: isRecording ? limit : Duration.zero,
          builder: (context, progress, _) => CustomPaint(
            size: const Size.square(_size),
            painter: _RingPainter(progress: progress, isActive: isRecording),
          ),
        ),
      ),
    ),
  );
}

class _RingPainter extends CustomPainter {
  const _RingPainter({required this.progress, required this.isActive});

  final double progress;
  final bool isActive;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2 - 3;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawCircle(center, radius, Paint()..color = const Color(0x59000000))
      ..drawCircle(center, radius, line..color = const Color(0x8CFFFFFF))
      ..drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -pi / 2,
        2 * pi * progress,
        false,
        line..color = const Color(0xFFFFFFFF),
      )
      ..drawCircle(
        center,
        radius * (isActive ? 0.5 : 0.7),
        Paint()..color = const Color(0xFFE8684A),
      );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.isActive != isActive;
}
