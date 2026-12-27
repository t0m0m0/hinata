import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:hinata/app/day_controller.dart';
import 'package:hinata/app/gate_controller.dart';
import 'package:hinata/gate/light_gate.dart';
import 'package:hinata/ui/camera_denied_view.dart';
import 'package:hinata/ui/copy.dart';
import 'package:hinata/ui/day_panel.dart';
import 'package:hinata/ui/developing_photo.dart';
import 'package:hinata/ui/scene_light.dart';

/// ただ1つの画面。状態に合わせて、見た目だけが変わる。
class HinataScreen extends StatefulWidget {
  /// [day] の状態を映す。
  const HinataScreen({
    required this.day,
    required this.onOpenSettings,
    super.key,
  });

  /// 空と声の流れ。
  final DayController day;

  /// iPhoneの設定を開く処理。
  final VoidCallback onOpenSettings;

  @override
  State<HinataScreen> createState() => _HinataScreenState();
}

class _HinataScreenState extends State<HinataScreen>
    with SingleTickerProviderStateMixin {
  final SceneLight _light = SceneLight();
  late final Ticker _ticker = createTicker(_onFrame);
  late final AppLifecycleListener _lifecycle;
  late GateState _announced = _gate.state;
  late final Listenable _changes = Listenable.merge([widget.day, _gate]);
  Duration _lastFrame = Duration.zero;

  GateController get _gate => widget.day.gate;

  @override
  void initState() {
    super.initState();
    _changes.addListener(_onChange);
    _lifecycle = AppLifecycleListener(onStateChange: _onLifecycle);
    unawaited(widget.day.enterForeground());
  }

  @override
  void dispose() {
    _changes.removeListener(_onChange);
    _lifecycle.dispose();
    _ticker.dispose();
    super.dispose();
  }

  void _onLifecycle(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        unawaited(widget.day.enterForeground());
      case AppLifecycleState.hidden ||
          AppLifecycleState.paused ||
          AppLifecycleState.detached:
        widget.day.enterBackground();
      case AppLifecycleState.inactive:
        // 通知センターやカメラの許可画面が重なっただけ。まだ前面にある。
        break;
    }
  }

  void _onChange() {
    _announce();
    // 止まっているあいだは描き直さず、電池を使わない。
    if (!_ticker.isActive) {
      _lastFrame = Duration.zero;
      unawaited(_ticker.start());
    }
  }

  void _onFrame(Duration elapsed) {
    final controller = _gate;
    final isMoving = _light.advance(
      elapsed - _lastFrame,
      state: controller.state,
      openProgress: controller.openProgress,
      sceneEv: controller.sceneEv,
      config: controller.config,
    );
    _lastFrame = elapsed;
    if (!isMoving) _ticker.stop();
    setState(() {});
  }

  void _announce() {
    final previous = _announced;
    final next = _gate.state;
    if (previous == next) return;
    _announced = next;
    // 次に開いたとき、同じ場所に書かれた前の写真が出ないようにする。
    if (next == GateState.locked) {
      imageCache
        ..clear()
        ..clearLiveImages();
    }
    // 開きかけて戻っただけなら、何度も読み上げない。
    if (previous == GateState.opening && next == GateState.locked) return;
    unawaited(
      SemanticsService.sendAnnouncement(View.of(context), switch (next) {
        GateState.locked => Copy.announceLocked,
        GateState.opening => Copy.announceOpening,
        GateState.open => Copy.announceOpen,
        GateState.fading => Copy.announceFading,
      }, Directionality.of(context)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = _gate;
    final isOpen = switch (controller.state) {
      GateState.open || GateState.fading => true,
      GateState.locked || GateState.opening => false,
    };
    return ColoredBox(
      color: const Color(0xFF050505),
      child: controller.isDenied
          ? CameraDeniedView(onOpenSettings: widget.onOpenSettings)
          : Stack(
              fit: StackFit.expand,
              children: [
                ExcludeSemantics(
                  excluding: isOpen,
                  child: Opacity(
                    opacity: (1 - _light.glow * 3).clamp(0, 1),
                    child: const _LockedMessage(),
                  ),
                ),
                IgnorePointer(
                  ignoring: !isOpen,
                  child: ExcludeSemantics(
                    excluding: !isOpen,
                    child: DevelopingPhoto(
                      glow: _light.glow,
                      develop: _light.develop,
                      reduceMotion: MediaQuery.reduceMotionOf(context),
                      skyPath: widget.day.skyPath,
                      isSkyPending: widget.day.isSkyPending,
                      skyFade: widget.day.config.skyFade,
                      child: DayPanel(day: widget.day),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _LockedMessage extends StatelessWidget {
  const _LockedMessage();

  @override
  Widget build(BuildContext context) => const SafeArea(
    child: Padding(
      padding: EdgeInsets.all(28),
      child: Stack(
        children: [
          Center(
            child: Text(
              Copy.locked,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(0xFFEDEAE4),
                fontSize: 19,
                height: 1.8,
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Text(
              Copy.sunCaution,
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFFA8A49C), fontSize: 13),
            ),
          ),
        ],
      ),
    ),
  );
}
