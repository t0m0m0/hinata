import 'package:hinata/app/day_controller.dart';

/// 画面に出す言葉。
abstract final class Copy {
  /// 閉じているとき。
  static const locked = '空の広いほうへ、かざしてください';

  /// 閉じているときの注意書き。
  static const sunCaution = '太陽は直接見ないでください';

  /// カメラを断られたとき。
  static const cameraDenied =
      '明るさを測り、空を1枚撮るためにカメラを使います。'
      '空の写真は、残すと選んだときだけ端末に保存します。送信はしません';

  /// 設定を開くボタン。
  static const openSettings = '設定を開く';

  /// 前回が昨日のとき。
  static const yesterday = 'きのうの空';

  /// 前回が昨日より前のとき。空いた日数は責めない。
  static const before = 'このあいだの空';

  /// まだ何も残していないとき。
  static const first = 'きょうの空';

  /// 流れているとき。
  static const playing = '声が流れています';

  /// 止めているとき。
  static const paused = 'とめています';

  /// 録っているとき。
  static const recording = '録っています';

  /// 残すか決めるとき。
  static const reviewing = 'この声を残しますか';

  /// 残し終えたとき。
  static const done = 'きょうの分は残しました';

  /// 初めて聴く前の案内。
  static const volumeGuide = '歩きながら聴くときは、まわりの音が聞こえる音量で';

  /// 録音ボタンの説明。
  static const holdToRecord = '押しているあいだ録れます（20秒まで）';

  /// 録り直すときの説明。
  static const holdToRedo = '押しているあいだ録り直せます';

  /// 録音ボタンの読み上げ。
  static const recordButton = '録音';

  /// 録音ボタンの使いかたの読み上げ。押し続けるのが難しいため、切り替え式になる。
  static const recordHint = 'ダブルタップで始め、もう一度で終わります';

  /// 聴くボタン。
  static const listen = '聴く';

  /// 録った声を聴き直すボタン。
  static const listenAgain = '聴き直す';

  /// 一時停止するボタン。
  static const pause = 'とめる';

  /// 続きから流すボタン。
  static const resume = 'つづける';

  /// 途中でやめるボタン。
  static const stop = 'ここでやめる';

  /// 残すボタン。
  static const keep = '残す';

  /// 空だけを残すボタン。
  static const keepSkyOnly = '空だけ残す';

  /// 消すボタン。
  static const delete = '消す';

  /// 消すボタンをもう一度確かめるとき。
  static const confirmDelete = '本当に消す';

  /// 開き始めたときの読み上げ。
  static const announceOpening = '明るくなってきました';

  /// 開いたときの読み上げ。
  static const announceOpen = '開きました';

  /// 薄れ始めたときの読み上げ。
  static const announceFading = '薄れてきました';

  /// 閉じたときの読み上げ。
  static const announceLocked = '閉じました。$locked';

  /// 利用者に知らせる文。
  static String notice(DayNotice notice) => switch (notice) {
    DayNotice.tooShort => '短すぎて録れませんでした。押したまま話してください',
    DayNotice.micReady => 'もう一度押すと録れます',
    DayNotice.micDenied => 'マイクを使えません。空だけでも残せます',
    DayNotice.recordFailed => '録れませんでした。もう一度ためしてください',
    DayNotice.playFailed => '流せませんでした。もう一度ためしてください',
    DayNotice.storageFailed => 'うまくいきませんでした。端末の空き容量を確かめてください',
  };
}
