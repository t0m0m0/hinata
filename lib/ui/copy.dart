/// 画面に出す言葉。
abstract final class Copy {
  /// 閉じているとき。
  static const locked = '空の広いほうへ、かざしてください';

  /// 閉じているときの注意書き。
  static const sunCaution = '太陽は直接見ないでください';

  /// カメラを断られたとき。
  static const cameraDenied = '明るさを測るためにカメラを使います。映像は保存も送信もしません';

  /// 設定を開くボタン。
  static const openSettings = '設定を開く';

  /// 写真に添える一言。フェーズ1では仮の文。
  static const caption = 'きのうの夕方、川まで歩いた。';

  /// 写真の読み上げ。
  static const photoLabel = '写真。夕暮れの空と川';

  /// 開き始めたときの読み上げ。
  static const announceOpening = '明るくなってきました';

  /// 開いたときの読み上げ。
  static const announceOpen = '開きました。$caption';

  /// 薄れ始めたときの読み上げ。
  static const announceFading = '薄れてきました';

  /// 閉じたときの読み上げ。
  static const announceLocked = '閉じました。$locked';
}
