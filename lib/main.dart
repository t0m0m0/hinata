import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:hinata/app/day_controller.dart';
import 'package:hinata/app/gate_controller.dart';
import 'package:hinata/debug/debug_light_source.dart';
import 'package:hinata/debug/debug_overlay.dart';
import 'package:hinata/diary/diary_store.dart';
import 'package:hinata/light/camera_light_source.dart';
import 'package:hinata/light/light_source.dart';
import 'package:hinata/light/sky_camera.dart';
import 'package:hinata/sound/device_voice_deck.dart';
import 'package:hinata/ui/hinata_screen.dart';

const _system = MethodChannel('hinata/system');

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // デバッグビルドはホーム画面から起動できず、屋外で測れない。
  // そこでprofileビルドにも計測機能を入れ、releaseビルドからだけ外す。
  if (kReleaseMode) {
    final day = _dayWith(const CameraLightSource());
    runApp(HinataApp(home: _screen(day)));
  } else {
    final source = DebugLightSource();
    final day = _dayWith(source);
    runApp(
      HinataApp(
        home: DebugOverlay(
          controller: day.gate,
          source: source,
          child: _screen(day),
        ),
      ),
    );
  }
}

DayController _dayWith(LightSource source) {
  final watch = Stopwatch()..start();
  return DayController(
    gate: GateController(source: source, now: () => watch.elapsed),
    store: FileDiaryStore(_folders),
    deck: DeviceVoiceDeck(),
    camera: const DeviceSkyCamera(),
    clock: DateTime.now,
  );
}

Future<DiaryFolders> _folders() async {
  final folders = await _system.invokeMapMethod<String, String>('folders');
  return (entries: folders!['entries']!, drafts: folders['drafts']!);
}

Widget _screen(DayController day) => HinataScreen(
  day: day,
  onOpenSettings: () => unawaited(_system.invokeMethod<void>('openSettings')),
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
