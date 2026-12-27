/// 明るさの揺れを指数移動平均でならす。
class EvSmoother {
  double? _value;

  /// 今の平均。まだ値がなければnull。
  double? get value => _value;

  /// [ev] を加えて、新しい平均を返す。
  double add(double ev, {required double smoothing}) {
    final previous = _value;
    return _value = previous == null
        ? ev
        : previous + smoothing * (ev - previous);
  }

  /// 前の明るさを忘れる。
  void reset() => _value = null;
}
