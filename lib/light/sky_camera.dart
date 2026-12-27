import 'package:flutter/services.dart';

/// 今かざしている空を1枚だけ撮る。
abstract interface class SkyCamera {
  /// [path] に写真を書く。撮れなければfalseを返す。
  Future<bool> capture(String path);
}

/// 明るさを測っている映像から1枚を取り出す、実機用のカメラ。
class DeviceSkyCamera implements SkyCamera {
  /// Swift側の SkyCapture とつながる。
  const DeviceSkyCamera();

  static const _channel = MethodChannel('hinata/sky');

  @override
  Future<bool> capture(String path) async =>
      await _channel.invokeMethod<bool>('capture', path) ?? false;
}
