import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:hinata/ui/copy.dart';

/// 白い紙から、写真が現像されるように浮かぶ。
class DevelopingPhoto extends StatelessWidget {
  /// [glow] は画面の明るさ、[develop] は現像の進み具合。どちらも0から1。
  const DevelopingPhoto({
    required this.glow,
    required this.develop,
    required this.reduceMotion,
    super.key,
  });

  /// 画面の明るさ。
  final double glow;

  /// 現像の進み具合。
  final double develop;

  /// trueなら、白さもぼかしも使わず単純に濃くする。
  final bool reduceMotion;

  static const _maxBlur = 14.0;

  @override
  Widget build(BuildContext context) {
    final progress = Curves.easeInOut.transform(develop);
    final photo = Image.asset(
      'assets/photo.jpg',
      fit: BoxFit.cover,
      excludeFromSemantics: true,
    );
    return Opacity(
      opacity: reduceMotion ? glow * develop : glow,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (reduceMotion)
            photo
          else
            ColorFiltered(
              colorFilter: ColorFilter.matrix(_developing(progress)),
              child: ImageFiltered(
                enabled: progress < 1,
                imageFilter: ImageFilter.blur(
                  sigmaX: _maxBlur * (1 - progress),
                  sigmaY: _maxBlur * (1 - progress),
                  tileMode: TileMode.clamp,
                ),
                child: photo,
              ),
            ),
          // 一言は、写真が見えてきてから遅れて出す。
          Opacity(
            opacity: const Interval(0.6, 1).transform(develop),
            child: const _Caption(),
          ),
        ],
      ),
    );
  }

  /// 白から濃くなり、色は形より遅れてつく。
  static List<double> _developing(double progress) {
    final color = progress * progress;
    final white = 255 * (1 - progress);
    // 白黒にするときの、赤、緑、青それぞれの重み。
    const r = 0.213;
    const g = 0.715;
    const b = 0.072;
    double mix(double weight, {bool own = false}) =>
        progress * (weight * (1 - color) + (own ? color : 0));
    return [
      ...[mix(r, own: true), mix(g), mix(b), 0, white],
      ...[mix(r), mix(g, own: true), mix(b), 0, white],
      ...[mix(r), mix(g), mix(b, own: true), 0, white],
      ...[0, 0, 0, 1, 0],
    ];
  }
}

class _Caption extends StatelessWidget {
  const _Caption();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    // 外でも読めるように、文字の下だけ暗くする。
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.center,
        end: Alignment.bottomCenter,
        colors: [Color(0x00000000), Color(0xB3000000)],
      ),
    ),
    child: SafeArea(
      child: Align(
        alignment: Alignment.bottomLeft,
        child: Padding(
          padding: EdgeInsets.fromLTRB(28, 28, 28, 44),
          child: Text(
            Copy.caption,
            style: TextStyle(
              color: Color(0xFFFFFFFF),
              fontSize: 22,
              height: 1.7,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    ),
  );
}
