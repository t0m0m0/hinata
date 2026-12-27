import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:hinata/app/gate_controller.dart';
import 'package:hinata/debug/debug_light_source.dart';
import 'package:hinata/debug/debug_overlay.dart';
import 'package:hinata/light/camera_light_source.dart';
import 'package:hinata/ui/hinata_screen.dart';

void main() {
  final clock = Stopwatch()..start();
  // デバッグビルドはホーム画面から起動できず、屋外で測れない。
  // そこでprofileビルドにも計測機能を入れ、releaseビルドからだけ外す。
  if (kReleaseMode) {
    final controller = GateController(
      source: const CameraLightSource(),
      now: () => clock.elapsed,
    );
    runApp(HinataApp(home: _screen(controller)));
  } else {
    final source = DebugLightSource();
    final controller = GateController(source: source, now: () => clock.elapsed);
    runApp(
      HinataApp(
        home: DebugOverlay(
          controller: controller,
          source: source,
          child: _screen(controller),
        ),
      ),
    );
  }
}

Widget _screen(GateController controller) => HinataScreen(
  controller: controller,
  onOpenSettings: () => unawaited(
    const MethodChannel('hinata/system').invokeMethod<void>('openSettings'),
  ),
);

/// アプリの土台。
class HinataApp extends StatelessWidget {
  /// [home] だけを表示する。
  const HinataApp({required this.home, super.key});

  /// ただ1つの画面。
  final Widget home;

  @override
  Widget build(BuildContext context) => WidgetsApp(
    title: 'ひなた',
    color: const Color(0xFF050505),
    debugShowCheckedModeBanner: false,
    // 日本語の字形で表示するため。
    locale: const Locale('ja'),
    supportedLocales: const [Locale('ja')],
    localizationsDelegates: const [DefaultWidgetsLocalizations.delegate],
    builder: (context, _) => AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: DefaultTextStyle(
        style: const TextStyle(fontSize: 16, locale: Locale('ja')),
        child: home,
      ),
    ),
  );
}
