import 'dart:io';
import 'dart:ui';

import 'package:flutter/widgets.dart';

/// 白い紙から、写真が現像されるように浮かぶ。
class DevelopingPhoto extends StatelessWidget {
  /// [glow] は画面の明るさ、[develop] は現像の進み具合。どちらも0から1。
  const DevelopingPhoto({
    required this.glow,
    required this.develop,
    required this.reduceMotion,
    required this.skyPath,
    required this.isSkyPending,
    required this.skyFade,
    required this.child,
    super.key,
  });

  /// 画面の明るさ。
  final double glow;

  /// 現像の進み具合。
  final double develop;

  /// trueなら、白さもぼかしも使わず単純に濃くする。
  final bool reduceMotion;

  /// 見せる空。なければ、はじめから入っている絵を使う。
  final String? skyPath;

  /// どの空を見せるか、まだ決まっていないか。
  final bool isSkyPending;

  /// 空が入れ替わるときの、溶け合う時間。
  final Duration skyFade;

  /// 写真の上に、遅れて出てくるもの。
  final Widget child;

  static const _maxBlur = 14.0;

  @override
  Widget build(BuildContext context) {
    final progress = Curves.easeInOut.transform(develop);
    final photo = AnimatedSwitcher(
      duration: skyFade,
      layoutBuilder: (current, previous) =>
          Stack(fit: StackFit.expand, children: [...previous, ?current]),
      child: KeyedSubtree(key: ValueKey((skyPath, isSkyPending)), child: _sky),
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
          // 言葉やボタンは、写真が見えてきてから遅れて出す。
          Opacity(
            opacity: const Interval(0.6, 1).transform(develop),
            child: child,
          ),
        ],
      ),
    );
  }

  Widget get _sky {
    if (isSkyPending) return const ColoredBox(color: Color(0xFFF4F1EA));
    final builtIn = Image.asset(
      'assets/photo.jpg',
      fit: BoxFit.cover,
      excludeFromSemantics: true,
    );
    final path = skyPath;
    if (path == null) return builtIn;
    return Image.file(
      File(path),
      fit: BoxFit.cover,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => builtIn,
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
