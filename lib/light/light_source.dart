import 'package:hinata/gate/exposure.dart';

/// カメラを使えるかどうか。
enum LightAccess {
  /// 使える。
  granted,

  /// 利用者か端末の設定で断られている。
  denied,

  /// カメラがない（シミュレータなど）。
  unavailable,
}

/// 明るさの供給元。
abstract interface class LightSource {
  /// 使う許可を求める。すでに決まっていれば、その結果を返す。
  Future<LightAccess> requestAccess();

  /// [interval] ごとの露出。購読しているあいだだけカメラが動く。
  Stream<Exposure> readings(Duration interval);
}
