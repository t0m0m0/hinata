import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:hinata/app/day_controller.dart';
import 'package:hinata/ui/copy.dart';
import 'package:hinata/ui/pill_button.dart';
import 'package:hinata/ui/record_button.dart';

/// 写真の下のほうに出る、言葉とボタン。
class DayPanel extends StatelessWidget {
  /// [day] の場面に合わせて中身が変わる。
  const DayPanel({required this.day, super.key});

  /// 空と声の流れ。
  final DayController day;

  @override
  Widget build(BuildContext context) {
    final step = day.step;
    final notice = day.notice;
    final guide = _guide(step);
    return DecoratedBox(
      // 外でも読めるように、文字の下だけ暗くする。
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment(0, -0.2),
          end: Alignment.bottomCenter,
          colors: [Color(0x00000000), Color(0xCC000000)],
        ),
      ),
      child: SafeArea(
        child: Align(
          alignment: Alignment.bottomCenter,
          child: SingleChildScrollView(
            // 文字を大きくしている人も、下のボタンにすぐ届くようにする。
            reverse: true,
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 36),
            child: DefaultTextStyle.merge(
              style: const TextStyle(color: Color(0xFFFFFFFF), height: 1.6),
              textAlign: TextAlign.center,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 18,
                children: [
                  if (notice != null)
                    Semantics(
                      liveRegion: true,
                      child: Text(Copy.notice(notice)),
                    ),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      _title(step),
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  if (step == DayStep.ready &&
                      day.previous?.voicePath != null &&
                      day.needsGuide)
                    const Text(Copy.volumeGuide),
                  if (_buttons(step) case final buttons when buttons.isNotEmpty)
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      alignment: WrapAlignment.center,
                      children: buttons,
                    ),
                  if (_canRecord(step))
                    RecordButton(
                      // 場面が変わっても、押している途中のボタンを保つ。
                      key: const ValueKey('record'),
                      isRecording: step == DayStep.recording,
                      limit: day.config.recordLimit,
                      onStart: day.startRecording,
                      onFinish: day.finishRecording,
                    ),
                  // 録音ボタンが指の下で動かないよう、この下は1行に保つ。
                  if (guide != null) Text(guide),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _title(DayStep step) => switch (step) {
    DayStep.ready when day.previous == null => Copy.first,
    DayStep.ready => day.isPreviousYesterday ? Copy.yesterday : Copy.before,
    DayStep.playing => Copy.playing,
    DayStep.paused => Copy.paused,
    DayStep.recording => Copy.recording,
    DayStep.reviewing => Copy.reviewing,
    DayStep.done => Copy.done,
  };

  String? _guide(DayStep step) => switch (step) {
    DayStep.ready || DayStep.recording => Copy.holdToRecord,
    DayStep.reviewing || DayStep.done => Copy.holdToRedo,
    DayStep.playing || DayStep.paused => null,
  };

  static bool _canRecord(DayStep step) => switch (step) {
    DayStep.playing || DayStep.paused => false,
    DayStep.ready ||
    DayStep.recording ||
    DayStep.reviewing ||
    DayStep.done => true,
  };

  List<Widget> _buttons(DayStep step) => switch (step) {
    DayStep.ready => [
      if (day.previous?.voicePath != null) _button(Copy.listen, day.listen),
      if (day.canKeepSkyOnly) _button(Copy.keepSkyOnly, day.keep),
    ],
    DayStep.playing => [_button(Copy.pause, day.pause)],
    DayStep.paused => [
      _button(Copy.resume, day.resume),
      _button(Copy.stop, day.stopListening),
    ],
    DayStep.recording => const [],
    DayStep.reviewing => [
      _button(Copy.listenAgain, day.listen),
      _button(Copy.keep, day.keep),
      _DeleteButton(
        key: const ValueKey('draft'),
        onDelete: day.discardDraftVoice,
      ),
    ],
    DayStep.done => [
      _DeleteButton(key: const ValueKey('today'), onDelete: day.deleteToday),
    ],
  };

  static Widget _button(String label, Future<void> Function() action) =>
      PillButton(
        key: ValueKey(label),
        label: label,
        onTap: () => unawaited(action()),
      );
}

/// 元に戻せないので、2回押して初めて消すボタン。
class _DeleteButton extends StatefulWidget {
  const _DeleteButton({required this.onDelete, super.key});

  final Future<void> Function() onDelete;

  @override
  State<_DeleteButton> createState() => _DeleteButtonState();
}

class _DeleteButtonState extends State<_DeleteButton> {
  bool _isConfirming = false;

  @override
  Widget build(BuildContext context) => PillButton(
    label: _isConfirming ? Copy.confirmDelete : Copy.delete,
    onTap: () {
      if (_isConfirming) unawaited(widget.onDelete());
      setState(() => _isConfirming = !_isConfirming);
    },
  );
}
