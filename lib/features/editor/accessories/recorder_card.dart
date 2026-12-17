import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/library_repository.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../toolbar/editor_theme.dart';
import 'accessory_state.dart';
import 'floating_card.dart';
import 'recorder_model.dart';
import 'timer_card.dart' show formatDuration;

const _recRed = Color(0xFFFF453A);

/// Karte zum Aufnehmen und Abspielen von Audio im Notizbuch.
class RecorderCard extends StatelessWidget {
  const RecorderCard({super.key, required this.area});

  final Size area;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final m = RecorderModel.instance;
    return ListenableBuilder(
      listenable: m,
      builder: (context, _) {
        final pos = m.position ?? const Offset(16, 76);
        return FloatingCard(
          title: l.accRecorder,
          icon: m.recording ? LucideIcons.disc : LucideIcons.mic,
          accent: m.recording ? _recRed : null,
          position: pos,
          width: 300,
          onMove: (p) {
            m.position = Offset(
              p.dx.clamp(0, area.width - 300),
              p.dy.clamp(0, area.height - 120),
            );
            m.changed();
          },
          onClose: () => AccessoryState.instance.close(Accessory.recorder),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  _RecordButton(
                    recording: m.recording,
                    busy: m.busy,
                    onTap: m.recording ? m.stop : m.start,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          formatDuration(m.elapsed),
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w600,
                            fontFeatures: [FontFeature.tabularFigures()],
                            color: EditorColors.text,
                          ),
                        ),
                        Text(
                          m.denied
                              ? l.recNoPermission
                              : m.recording
                              ? (m.paused ? l.recPaused : l.recRunning)
                              : l.recHint,
                          style: TextStyle(
                            fontSize: 12,
                            color: m.denied
                                ? EditorColors.danger
                                : EditorColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (m.recording)
                    CardButton(
                      icon: m.paused ? LucideIcons.play : LucideIcons.pause,
                      tooltip: m.paused ? l.recResume : l.recPause,
                      onTap: m.togglePause,
                    ),
                ],
              ),
              const SizedBox(height: 12),
              const Divider(height: 1, color: EditorColors.hairline),
              const SizedBox(height: 6),
              if (m.recordings.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text(
                    l.recEmpty,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      color: EditorColors.textMuted,
                    ),
                  ),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 220),
                  child: ListView(
                    shrinkWrap: true,
                    padding: EdgeInsets.zero,
                    children: [
                      for (final (i, r) in m.recordings.indexed)
                        _RecordingRow(
                          info: r,
                          name: l.recName(m.recordings.length - i),
                          model: m,
                          deleteLabel: l.delete,
                        ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _RecordButton extends StatelessWidget {
  const _RecordButton({
    required this.recording,
    required this.busy,
    required this.onTap,
  });
  final bool recording;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const ValueKey('rec-button'),
      onTap: busy ? null : onTap,
      child: Container(
        width: 54,
        height: 54,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white70, width: 3),
        ),
        alignment: Alignment.center,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: recording ? 20 : 40,
          height: recording ? 20 : 40,
          decoration: BoxDecoration(
            color: _recRed.withValues(alpha: busy ? 0.5 : 1),
            borderRadius: BorderRadius.circular(recording ? 5 : 20),
          ),
        ),
      ),
    );
  }
}

class _RecordingRow extends StatelessWidget {
  const _RecordingRow({
    required this.info,
    required this.name,
    required this.model,
    required this.deleteLabel,
  });
  final RecordingInfo info;
  final String name;
  final RecorderModel model;
  final String deleteLabel;

  @override
  Widget build(BuildContext context) {
    final active = model.playingId == info.id;
    final len = active && model.playLen > Duration.zero
        ? model.playLen
        : info.duration;
    final progress = active && len.inMilliseconds > 0
        ? (model.playPos.inMilliseconds / len.inMilliseconds).clamp(0.0, 1.0)
        : 0.0;
    final t = info.createdAt;
    String two(int v) => v.toString().padLeft(2, '0');
    final when =
        '${two(t.day)}.${two(t.month)}. ${two(t.hour)}:${two(t.minute)}';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          CardButton(
            icon: active && model.playing
                ? LucideIcons.pause
                : LucideIcons.play,
            filled: active,
            onTap: model.recording ? null : () => model.togglePlay(info),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: EditorColors.text,
                        ),
                      ),
                    ),
                    Text(
                      active
                          ? '${formatDuration(model.playPos)} / ${formatDuration(len)}'
                          : formatDuration(len),
                      style: const TextStyle(
                        fontSize: 11,
                        fontFeatures: [FontFeature.tabularFigures()],
                        color: EditorColors.textMuted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                LayoutBuilder(
                  builder: (context, c) => GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: active
                        ? (d) => model.seek(d.localPosition.dx / c.maxWidth)
                        : null,
                    child: SizedBox(
                      height: 10,
                      child: Center(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(2),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 4,
                            backgroundColor: Colors.white.withValues(
                              alpha: 0.1,
                            ),
                            color: EditorColors.accent,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  when,
                  style: const TextStyle(
                    fontSize: 11,
                    color: EditorColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          CardButton(
            icon: LucideIcons.trash2,
            tooltip: deleteLabel,
            color: EditorColors.danger,
            onTap: () => model.delete(info),
          ),
        ],
      ),
    );
  }
}
