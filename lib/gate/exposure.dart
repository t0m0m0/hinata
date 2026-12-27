import 'dart:math';

/// カメラから読んだ、ある瞬間の露出。
class Exposure {
  /// カメラの値をそのまま受け取る。不正な値でもよい。
  const Exposure({
    required this.aperture,
    required this.shutter,
    required this.iso,
    required this.offset,
  });

  /// 絞り（N）。
  final double aperture;

  /// 露光時間（秒）。
  final double shutter;

  /// ISO感度。
  final double iso;

  /// 自動露出が追いついていない分（exposureTargetOffset）。
  final double offset;

  /// ISO 100に換算した露出値。値が不正ならnull。
  double? get ev100 {
    if (!_isUsable(aperture) || !_isUsable(shutter) || !_isUsable(iso)) {
      return null;
    }
    final ev = _log2(aperture * aperture / shutter) - _log2(iso / 100);
    return ev.isFinite ? ev : null;
  }

  /// 目の前の明るさの推定値。値が不正ならnull。
  ///
  /// [offset] の符号が想定どおりかは、実機で確かめる必要がある。
  double? get sceneEv {
    final ev = ev100;
    return ev == null || !offset.isFinite ? null : ev + offset;
  }

  static bool _isUsable(double value) => value.isFinite && value > 0;

  static double _log2(double value) => log(value) / ln2;
}
