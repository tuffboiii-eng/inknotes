import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../data/providers.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../models/enums.dart';
import '../library/widgets/popover_menu.dart';
import 'pdf_service.dart';

/// Blendet eine kleine Fortschrittsanzeige ein, solange [task] läuft.
Future<T> withProgress<T>(
  BuildContext context,
  String message,
  Future<T> Function() task,
) async {
  final nav = Navigator.of(context, rootNavigator: true);
  var shown = true;
  showGeneralDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: Colors.black.withValues(alpha: 0.18),
    transitionDuration: const Duration(milliseconds: 160),
    pageBuilder: (ctx, _, _) => PopScope(
      canPop: false,
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 22),
          decoration: BoxDecoration(
            color: ctx.isDark ? const Color(0xFF2C2C2E) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [
              BoxShadow(color: Color(0x33000000), blurRadius: 24),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CupertinoActivityIndicator(radius: 14),
              const SizedBox(height: 14),
              DefaultTextStyle(
                style: TextStyle(fontSize: 15, color: ctx.label),
                child: Text(message),
              ),
            ],
          ),
        ),
      ),
    ),
  ).whenComplete(() => shown = false);
  try {
    return await task();
  } finally {
    if (shown) nav.pop();
  }
}

/// Wählt ein PDF und legt daraus ein neues Notizbuch an.
/// Liefert die ID des Notizbuchs (oder null bei Abbruch/Fehler).
Future<String?> importPdfAsNotebook(
  BuildContext context,
  WidgetRef ref, {
  String? folderId,
}) async {
  final l = AppLocalizations.of(context);
  final repo = ref.read(repositoryProvider);
  final PickedPdf? file;
  try {
    file = await pickPdf();
  } catch (_) {
    if (context.mounted) showToast(context, l.pdfImportFailed);
    return null;
  }
  if (file == null || !context.mounted) return null;
  final picked = file;
  try {
    return await withProgress(context, l.importingPdf, () async {
      final sizes = await readPdfPageSizes(picked.bytes);
      if (sizes.isEmpty) throw StateError('no pages');
      return repo.createNotebookFromPdf(
        title: picked.title,
        folderId: folderId,
        data: picked.bytes,
        pageSizes: sizes,
        coverColor:
            kCoverColors[picked.title.hashCode.abs() % kCoverColors.length]
                .toARGB32(),
      );
    });
  } catch (e, st) {
    debugPrint('PDF import failed: $e\n$st');
    if (context.mounted) showToast(context, l.pdfImportFailed);
    return null;
  }
}

/// Fügt die Seiten eines PDFs in ein bestehendes Notizbuch ein.
Future<bool> importPdfInto(
  BuildContext context,
  WidgetRef ref,
  String notebookId, {
  int? atIndex,
}) async {
  final l = AppLocalizations.of(context);
  final repo = ref.read(repositoryProvider);
  final PickedPdf? file;
  try {
    file = await pickPdf();
  } catch (_) {
    if (context.mounted) showToast(context, l.pdfImportFailed);
    return false;
  }
  if (file == null || !context.mounted) return false;
  final picked = file;
  try {
    await withProgress(context, l.importingPdf, () async {
      final sizes = await readPdfPageSizes(picked.bytes);
      if (sizes.isEmpty) throw StateError('no pages');
      await repo.addPdfPages(
        notebookId,
        name: picked.title,
        data: picked.bytes,
        pageSizes: sizes,
        atIndex: atIndex,
      );
    });
    return true;
  } catch (e, st) {
    debugPrint('PDF import failed: $e\n$st');
    if (context.mounted) showToast(context, l.pdfImportFailed);
    return false;
  }
}
