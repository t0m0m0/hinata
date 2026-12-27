import 'package:flutter/services.dart';
import 'package:hinata/app/gate_controller.dart';

/// 測った値を端末内のCSVに残す。書き出すのは、共有を押したときだけ。
class MeasurementLog {
  /// Swift側の MeasurementLog とつながる。
  const MeasurementLog();

  static const _channel = MethodChannel('hinata/measurements');

  /// 測る場所（仕様の完了条件にある6か所）。
  static const places = ['晴れ', '曇り', '日陰', '窓際', '室内', '夜'];

  /// CSVの見出し。
  static const header =
      'recorded_at,place,state,smoothed_ev,scene_ev,ev100,'
      'aperture,shutter_s,iso,offset,open_ev,keep_ev';

  /// 今の値を1行加える。まだ値がなければfalseを返す。
  Future<bool> record(
    GateController controller, {
    required String place,
    required DateTime at,
  }) async {
    final row = rowOf(controller, place: place, at: at);
    if (row == null) return false;
    await _channel.invokeMethod<void>('append', {'header': header, 'row': row});
    return true;
  }

  /// 共有シートを開く。まだ記録がなければfalseを返す。
  Future<bool> share() async =>
      await _channel.invokeMethod<bool>('share') ?? false;

  /// CSVの1行を作る。
  static String? rowOf(
    GateController controller, {
    required String place,
    required DateTime at,
  }) {
    final exposure = controller.exposure;
    if (exposure == null) return null;
    return [
      at.toIso8601String(),
      place,
      controller.state.name,
      controller.sceneEv?.toStringAsFixed(2) ?? '',
      exposure.sceneEv?.toStringAsFixed(2) ?? '',
      exposure.ev100?.toStringAsFixed(2) ?? '',
      exposure.aperture,
      exposure.shutter,
      exposure.iso,
      exposure.offset,
      controller.config.openEv,
      controller.config.keepEv,
    ].join(',');
  }
}
