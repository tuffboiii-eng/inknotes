import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../data/providers.dart';
import '../../l10n/gen/app_localizations.dart';
import '../library/widgets/popover_menu.dart';
import '../pdf/pdf_import.dart' show withProgress;
import '../pdf/pdf_service.dart';
import 'ui/scanner_screen.dart';

/// Breite einer gescannten Seite in Punkt (A4 hoch bzw. quer).
const _portraitWidth = 595.28;
const _landscapeWidth = 841.89;

/// Baut ein PDF mit je einer Seite pro Scan. Die Bilder werden unverändert
/// (volle Auflösung) eingebettet, das Seitenformat folgt dem Bild.
Future<Uint8List> buildScanPdf(List<ScanOutput> pages) async {
  final doc = pw.Document(title: 'Scan', creator: 'InkNotes');
  for (final p in pages) {
    final landscape = p.size.width > p.size.height;
    final w = landscape ? _landscapeWidth : _portraitWidth;
    final h = w * p.size.height / p.size.width;
    final image = pw.MemoryImage(p.jpeg);
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat(w, h, marginAll: 0),
        build: (_) => pw.Image(image, fit: pw.BoxFit.fill, width: w, height: h),
      ),
    );
  }
  return doc.save();
}

/// Öffnet den Scanner und fügt die Seiten ab [atIndex] in das Notizbuch ein.
/// Jede Seite wird eine normale Notizbuchseite mit dem Scan als Hintergrund.
/// Liefert die Anzahl der eingefügten Seiten.
Future<int> scanIntoNotebook(
  BuildContext context,
  WidgetRef ref,
  String notebookId, {
  required int atIndex,
}) async {
  final l = AppLocalizations.of(context);
  final pages = await showScanner(context);
  if (pages == null || pages.isEmpty || !context.mounted) return 0;
  try {
    await withProgress(context, l.scanInserting, () async {
      final pdf = await buildScanPdf(pages);
      final sizes = await readPdfPageSizes(pdf);
      final name =
          'Scan ${DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now())}';
      await ref
          .read(repositoryProvider)
          .addPdfPages(
            notebookId,
            name: name,
            data: pdf,
            pageSizes: sizes.length == pages.length
                ? sizes
                : [
                    for (final p in pages)
                      Size(
                        p.size.width > p.size.height
                            ? _landscapeWidth
                            : _portraitWidth,
                        (p.size.width > p.size.height
                                ? _landscapeWidth
                                : _portraitWidth) *
                            p.size.height /
                            p.size.width,
                      ),
                  ],
            atIndex: atIndex,
          );
    });
    return pages.length;
  } catch (e, st) {
    debugPrint('Scan insert failed: $e\n$st');
    if (context.mounted) showToast(context, l.scanInsertFailed);
    return 0;
  }
}
