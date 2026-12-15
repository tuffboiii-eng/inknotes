import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/haptics.dart';
import '../../core/settings.dart';
import '../../core/theme.dart';
import '../../data/providers.dart';
import '../../l10n/gen/app_localizations.dart';
import '../library/widgets/popover_menu.dart';
import '../pdf/pdf_service.dart';
import '../search/text_indexer.dart';
import 'backup_service.dart';

const _lastBackupKey = 'lastBackupAt';

/// Einstellungen → Datensicherung: Sicherung erstellen / wiederherstellen.
class BackupSection extends ConsumerStatefulWidget {
  const BackupSection({super.key});

  @override
  ConsumerState<BackupSection> createState() => _BackupSectionState();
}

class _BackupSectionState extends ConsumerState<BackupSection> {
  bool _busy = false;

  Future<void> _create(BuildContext anchor) async {
    final l = AppLocalizations.of(context);
    Haptics.light();
    setState(() => _busy = true);
    try {
      final now = DateTime.now();
      final bytes = await createBackup(ref.read(databaseProvider), now: now);
      if (!anchor.mounted) return;
      await shareFile(
        anchor,
        bytes: bytes,
        fileName: backupFileName(now),
        mimeType: 'application/zip',
      );
      await ref
          .read(sharedPrefsProvider)
          .setString(_lastBackupKey, now.toIso8601String());
    } catch (e) {
      debugPrint('Backup fehlgeschlagen: $e');
      if (mounted) showToast(context, l.backupFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore() async {
    final l = AppLocalizations.of(context);
    Haptics.light();
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['zip'],
    );
    if (files.isEmpty || !mounted) return;
    final ok = await showConfirmDialog(
      context,
      title: l.restoreBackup,
      message: l.restoreConfirm,
      confirmLabel: l.restore,
      cancelLabel: l.cancel,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      final bytes = await files.first.readAsBytes();
      final r = await restoreBackup(ref.read(databaseProvider), bytes);
      Haptics.medium();
      if (mounted) {
        showToast(
          context,
          r.notebooks == 0 && r.folders == 0
              ? l.restoreNothingNew
              : l.restoreDone(r.notebooks),
        );
      }
    } on BackupFormatException {
      if (mounted) showToast(context, l.notABackup);
    } catch (e) {
      debugPrint('Wiederherstellen fehlgeschlagen: $e');
      if (mounted) showToast(context, l.restoreFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final last = DateTime.tryParse(
      ref.watch(sharedPrefsProvider).getString(_lastBackupKey) ?? '',
    );
    final locale = Localizations.localeOf(context).toString();
    final lastText = last == null
        ? l.noBackupYet
        : l.lastBackup(DateFormat.yMMMd(locale).add_Hm().format(last));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l.backupInfo,
          style: TextStyle(fontSize: 14, color: context.label, height: 1.35),
        ),
        const SizedBox(height: 6),
        Text(
          lastText,
          style: TextStyle(fontSize: 13, color: context.secondaryLabel),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Builder(
                builder: (anchor) => _ActionButton(
                  icon: CupertinoIcons.arrow_up_doc,
                  label: l.createBackup,
                  filled: true,
                  onPressed: _busy ? null : () => _create(anchor),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _ActionButton(
                icon: CupertinoIcons.arrow_down_doc,
                label: l.restoreBackup,
                onPressed: _busy ? null : _restore,
              ),
            ),
          ],
        ),
        if (_busy)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: CupertinoActivityIndicator(),
          ),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.filled = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final fg = filled ? Colors.white : context.accent;
    return CupertinoButton(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      color: filled ? context.accent : context.accent.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(10),
      onPressed: onPressed,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 18, color: fg),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Einstellungen → Suche: Stand der Handschrift-Erkennung.
class SearchStatusSection extends ConsumerWidget {
  const SearchStatusSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    return ValueListenableBuilder(
      valueListenable: ref.watch(textIndexerProvider).status,
      builder: (context, s, _) {
        final (icon, text) = !s.available
            ? (CupertinoIcons.info_circle, l.handwritingSearchAppOnly)
            : s.busy
            ? (
                CupertinoIcons.hourglass,
                l.recognitionProgress(s.done, s.total),
              )
            : (CupertinoIcons.checkmark_seal, l.recognitionDone);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l.searchInfo,
              style: TextStyle(
                fontSize: 14,
                color: context.label,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(icon, size: 17, color: context.secondaryLabel),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    text,
                    style: TextStyle(
                      fontSize: 13,
                      color: context.secondaryLabel,
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
