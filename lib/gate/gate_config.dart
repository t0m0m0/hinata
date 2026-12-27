/// しきい値と時間の初期値。実機で調整するので、数値はここだけに置く。
class GateConfig {
  /// 省略した値には初期値を使う。
  const GateConfig({
    this.openEv = 11,
    this.keepEv = 8,
    this.brightEv = 15,
    this.openHold = const Duration(seconds: 1),
    this.fadeAfter = const Duration(seconds: 10),
    this.fadeDuration = const Duration(seconds: 3),
    this.developDuration = const Duration(milliseconds: 2500),
    this.staleAfter = const Duration(seconds: 2),
    this.sampleInterval = const Duration(milliseconds: 100),
    this.smoothing = 0.3,
  });

  /// これ以上で開き始める。
  final double openEv;

  /// 開いた後、これ以上なら開いたまま。
  ///
  /// [openEv] より低いのは、開いた後は手元に持ち替えて読むから。
  final double keepEv;

  /// 画面の白さが最大になる明るさ。晴天の目安。見た目だけに使う。
  final double brightEv;

  /// [openEv] 以上がこの時間続いたら開く。
  final Duration openHold;

  /// [keepEv] 未満がこの時間続くと薄れ始める。
  final Duration fadeAfter;

  /// 薄れきるまでの時間。
  final Duration fadeDuration;

  /// 開いてから、写真が現像されきるまでの時間。見た目だけに使う。
  final Duration developDuration;

  /// 有効な値がこの時間来なければ、暗いとみなす。
  ///
  /// カメラが止まったとき、最後の明るさのまま開き続けるのを防ぐ。
  final Duration staleAfter;

  /// 明るさを取得する間隔。
  final Duration sampleInterval;

  /// 移動平均の係数。大きいほど新しい値にすばやく従う。
  final double smoothing;

  /// しきい値だけを差し替える。
  GateConfig copyWith({double? openEv, double? keepEv}) => GateConfig(
    openEv: openEv ?? this.openEv,
    keepEv: keepEv ?? this.keepEv,
    brightEv: brightEv,
    openHold: openHold,
    fadeAfter: fadeAfter,
    fadeDuration: fadeDuration,
    developDuration: developDuration,
    staleAfter: staleAfter,
    sampleInterval: sampleInterval,
    smoothing: smoothing,
  );
}

/// 声と写真に使う数値。
class DayConfig {
  /// 省略した値には初期値を使う。
  const DayConfig({
    this.recordLimit = const Duration(seconds: 20),
    this.recordMinimum = const Duration(milliseconds: 700),
    this.pauseExpiry = const Duration(minutes: 10),
    this.captureTimeout = const Duration(seconds: 2),
    this.skyFade = const Duration(milliseconds: 600),
  });

  /// 録音の最長時間。
  final Duration recordLimit;

  /// これより短い録音は、押しまちがいとみなして捨てる。
  final Duration recordMinimum;

  /// 背面で一時停止したままこの時間がたつと、次に前面へ来たとき閉じている。
  final Duration pauseExpiry;

  /// 空の写真をこの時間だけ待つ。撮れなければ写真なしで進む。
  final Duration captureTimeout;

  /// 空の写真が入れ替わるときの、溶け合う時間。見た目だけに使う。
  final Duration skyFade;
}
