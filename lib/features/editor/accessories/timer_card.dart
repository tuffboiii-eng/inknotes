import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/haptics.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../toolbar/editor_theme.dart';
import 'accessory_state.dart';
import 'floating_card.dart';

enum TimerMode { stopwatch, countdown }

/// Zeitmesser: Stoppuhr und Timer. Läuft weiter, auch wenn die Karte
/// geschlossen ist.
class TimerModel extends ChangeNotifier {
  TimerModel._();
  static final instance = TimerModel._();

  TimerMode mode = TimerMode.countdown;
  Offset? position;

  // Stoppuhr
  final _watch = Stopwatch();
  Duration get elapsed => _watch.elapsed;
  bool get watchRunning => _watch.isRunning;

  // Timer
  Duration total = const Duration(minutes: 5);
  DateTime? _endsAt;
  Duration _left = const Duration(minutes: 5);
  bool finished = false;

  bool get countdownRunning => _endsAt != null;
  Duration get left {
    final end = _endsAt;
    if (end == null) return _left;
    final d = end.difference(DateTime.now());
    return d.isNegative ? Duration.zero : d;
  }

  bool get running =>
      mode == TimerMode.stopwatch ? watchRunning : countdownRunning;

  Timer? _tick;

  void _ensureTick() {
    if (_tick != null) return;
    _tick = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (_endsAt != null && left == Duration.zero) {
        _endsAt = null;
        _left = Duration.zero;
        finished = true;
        Haptics.heavy();
        Timer(const Duration(milliseconds: 250), Haptics.heavy);
        Timer(const Duration(milliseconds: 500), Haptics.heavy);
      }
      if (!watchRunning && _endsAt == null) {
        _tick?.cancel();
        _tick = null;
      }
      notifyListeners();
    });
  }

  void changed() => notifyListeners();

  void setMode(TimerMode m) {
    mode = m;
    notifyListeners();
  }

  void startPause() {
    if (mode == TimerMode.stopwatch) {
      _watch.isRunning ? _watch.stop() : _watch.start();
    } else if (_endsAt != null) {
      _left = left;
      _endsAt = null;
    } else {
      if (_left == Duration.zero) _left = total;
      finished = false;
      _endsAt = DateTime.now().add(_left);
    }
    _ensureTick();
    notifyListeners();
  }

  void reset() {
    if (mode == TimerMode.stopwatch) {
      _watch
        ..stop()
        ..reset();
    } else {
      _endsAt = null;
      _left = total;
      finished = false;
    }
    notifyListeners();
  }

  void setTotal(Duration d) {
    if (d < const Duration(seconds: 10)) d = const Duration(seconds: 10);
    if (d > const Duration(hours: 10)) d = const Duration(hours: 10);
    total = d;
    if (_endsAt == null) _left = d;
    finished = false;
    notifyListeners();
  }
}

String formatDuration(Duration d, {bool tenths = false}) {
  final h = d.inHours;
  final m = d.inMinutes % 60;
  final s = d.inSeconds % 60;
  String two(int v) => v.toString().padLeft(2, '0');
  final base = h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
  if (!tenths) return base;
  return '$base,${(d.inMilliseconds % 1000) ~/ 100}';
}

class TimerCard extends StatelessWidget {
  const TimerCard({super.key, required this.area});

  /// Größe der Arbeitsfläche (für die Startposition).
  final Size area;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final m = TimerModel.instance;
    return ListenableBuilder(
      listenable: m,
      builder: (context, _) {
        final pos = m.position ?? Offset(area.width - 300, 76);
        final watch = m.mode == TimerMode.stopwatch;
        final shown = watch ? m.elapsed : m.left;
        return FloatingCard(
          title: l.accTimer,
          icon: LucideIcons.timer,
          position: pos,
          width: 280,
          onMove: (p) {
            m.position = Offset(
              p.dx.clamp(0, area.width - 280),
              p.dy.clamp(0, area.height - 120),
            );
            m.changed();
          },
          onClose: () => AccessoryState.instance.close(Accessory.timer),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CupertinoSlidingSegmentedControl<TimerMode>(
                groupValue: m.mode,
                backgroundColor: Colors.white.withValues(alpha: 0.08),
                thumbColor: EditorColors.popoverRaised,
                children: {
                  TimerMode.countdown: _seg(l.timerCountdown),
                  TimerMode.stopwatch: _seg(l.timerStopwatch),
                },
                onValueChanged: (v) {
                  if (v != null) m.setMode(v);
                },
              ),
              const SizedBox(height: 14),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 200),
                style: TextStyle(
                  fontSize: 42,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: !watch && m.finished
                      ? EditorColors.danger
                      : EditorColors.text,
                ),
                child: Text(
                  formatDuration(shown, tenths: watch),
                  textAlign: TextAlign.center,
                ),
              ),
              if (!watch && m.finished)
                Text(
                  l.timerDone,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    color: EditorColors.danger,
                  ),
                ),
              if (!watch && !m.countdownRunning) ...[
                const SizedBox(height: 10),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final min in const [1, 5, 10, 15, 25, 45])
                      _Chip(
                        label: '$min min',
                        selected: m.total == Duration(minutes: min),
                        onTap: () => m.setTotal(Duration(minutes: min)),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CardButton(
                      icon: LucideIcons.minus,
                      tooltip: '−1 min',
                      onTap: () =>
                          m.setTotal(m.total - const Duration(minutes: 1)),
                    ),
                    const SizedBox(width: 10),
                    CardButton(
                      icon: LucideIcons.plus,
                      tooltip: '+1 min',
                      onTap: () =>
                          m.setTotal(m.total + const Duration(minutes: 1)),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: CardButton(
                      icon: m.running ? LucideIcons.pause : LucideIcons.play,
                      label: m.running ? l.timerPause : l.timerStart,
                      filled: true,
                      onTap: m.startPause,
                    ),
                  ),
                  const SizedBox(width: 8),
                  CardButton(
                    icon: LucideIcons.rotateCcw,
                    tooltip: l.timerReset,
                    onTap: m.reset,
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  static Widget _seg(String t) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Text(
      t,
      style: const TextStyle(fontSize: 13, color: EditorColors.text),
    ),
  );
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: selected
            ? EditorColors.accent
            : Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 13,
          color: selected ? Colors.white : EditorColors.text,
          fontWeight: FontWeight.w500,
        ),
      ),
    ),
  );
}
