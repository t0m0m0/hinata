import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:hinata/app/gate_controller.dart';
import 'package:hinata/debug/debug_light_source.dart';
import 'package:hinata/debug/debug_slider.dart';
import 'package:hinata/debug/measurement_log.dart';

/// 長押しで計測の表示を重ねる。releaseビルドには入れない。
class DebugOverlay extends StatefulWidget {
  /// [child] の上に重ねる。
  const DebugOverlay({
    required this.controller,
    required this.source,
    required this.child,
    this.log = const MeasurementLog(),
    super.key,
  });

  /// 測る対象。
  final GateController controller;

  /// 偽の明るさに切り替えられる供給元。
  final DebugLightSource source;

  /// 記録の書き込み先。
  final MeasurementLog log;

  /// 本来の画面。
  final Widget child;

  @override
  State<DebugOverlay> createState() => _DebugOverlayState();
}

class _DebugOverlayState extends State<DebugOverlay> {
  static const _minEv = 0.0;
  static const _maxEv = 18.0;

  bool _isVisible = false;
  String _message = '';

  void _toggle() => setState(() => _isVisible = !_isVisible);

  void _setOpenEv(double value) {
    final config = widget.controller.config;
    // openEvがkeepEvを下回ると、開いた直後に閉じ始めてしまう。
    widget.controller.config = config.copyWith(
      openEv: value < config.keepEv ? config.keepEv : value,
    );
  }

  void _setKeepEv(double value) {
    final config = widget.controller.config;
    widget.controller.config = config.copyWith(
      keepEv: value > config.openEv ? config.openEv : value,
    );
  }

  Future<void> _record(String place) => _run(() async {
    final isRecorded = await widget.log.record(
      widget.controller,
      place: place,
      at: DateTime.now(),
    );
    return isRecorded ? '$placeを記録しました' : 'まだ値がありません';
  });

  Future<void> _share() =>
      _run(() async => await widget.log.share() ? '' : 'まだ記録がありません');

  Future<void> _run(Future<String> Function() action) async {
    String message;
    try {
      message = await action();
    } on PlatformException catch (error) {
      message = '失敗しました: ${error.message}';
    }
    if (mounted) setState(() => _message = message);
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onLongPress: _toggle,
    child: Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (_isVisible)
          Align(
            alignment: Alignment.topCenter,
            child: SafeArea(
              child: ListenableBuilder(
                listenable: widget.controller,
                builder: (context, _) => _panel(),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _panel() {
    final controller = widget.controller;
    final source = widget.source;
    final exposure = controller.exposure;
    String show(double? value, [int digits = 2]) =>
        value == null || !value.isFinite ? '-' : value.toStringAsFixed(digits);
    final shutter = exposure?.shutter;
    final readings = [
      '状態 ${controller.state.name}',
      'sceneEv ${show(controller.sceneEv)}（生 ${show(exposure?.sceneEv)}）',
      'N ${show(exposure?.aperture)}  '
          't 1/${show(shutter == null ? null : 1 / shutter, 0)}  '
          'ISO ${show(exposure?.iso, 0)}  '
          'offset ${show(exposure?.offset)}',
    ];
    return ColoredBox(
      color: const Color(0xD9101010),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: Color(0xFFFFFFFF), fontSize: 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final line in readings) Text(line),
              DebugSlider(
                label: 'openEv',
                value: controller.config.openEv,
                min: _minEv,
                max: _maxEv,
                onChanged: _setOpenEv,
              ),
              DebugSlider(
                label: 'keepEv',
                value: controller.config.keepEv,
                min: _minEv,
                max: _maxEv,
                onChanged: _setKeepEv,
              ),
              if (source.useFake)
                DebugSlider(
                  label: '偽の明るさ',
                  value: source.fake.ev ?? _minEv,
                  min: _minEv,
                  max: _maxEv,
                  onChanged: (ev) => setState(() => source.fake.ev = ev),
                ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final place in MeasurementLog.places)
                    _Chip(place, () => unawaited(_record(place))),
                  _Chip('CSVを共有', () => unawaited(_share())),
                  if (!source.isFakeOnly)
                    _Chip(
                      source.useFake ? 'カメラに戻す' : '偽の明るさ',
                      () => setState(() => source.useFake = !source.useFake),
                    ),
                ],
              ),
              if (_message.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(_message),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.label, this.onTap);

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: DecoratedBox(
        decoration: const ShapeDecoration(
          shape: StadiumBorder(side: BorderSide(color: Color(0x99FFFFFF))),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Text(label),
        ),
      ),
    ),
  );
}
