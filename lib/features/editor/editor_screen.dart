import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../models/enums.dart';
import '../library/widgets/new_notebook_sheet.dart';
import '../paper/paper_painter.dart';

final _notebookProvider = StreamProvider.family<Notebook?, String>(
  (ref, id) => ref.watch(repositoryProvider).watchNotebook(id),
);
final _pagesProvider = StreamProvider.family<List<NotePage>, String>(
  (ref, id) => ref.watch(repositoryProvider).watchPages(id),
);

/// Notizbuch-Ansicht. In Phase 1 werden nur die Seiten mit ihrer Vorlage
/// angezeigt; Stifte & Co. folgen in Phase 2.
class EditorScreen extends ConsumerWidget {
  const EditorScreen({super.key, required this.notebookId});
  final String notebookId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final notebook = ref.watch(_notebookProvider(notebookId)).value;
    final pages = ref.watch(_pagesProvider(notebookId)).value ?? const [];
    final labels = plannerLabels(context);

    return Scaffold(
      backgroundColor: context.isDark
          ? const Color(0xFF111113)
          : const Color(0xFFE9E9EE),
      body: Column(
        children: [
          Container(
            color: context.surface,
            child: SafeArea(
              bottom: false,
              child: SizedBox(
                height: 50,
                child: NavigationToolbar(
                  leading: CupertinoButton(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    onPressed: () => Navigator.of(context).pop(),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // CupertinoIcons.back wird hier bewusst verwendet: so bleibt das Symbol beim
                        // Icon-Tree-Shaking erhalten (die Cupertino-Navigationsleiste
                        // zeichnet es als Text und wird sonst nicht erkannt).
                        const Icon(CupertinoIcons.back, size: 26),
                        const SizedBox(width: 2),
                        Text(l.documents),
                      ],
                    ),
                  ),
                  middle: Text(
                    notebook?.title ?? '',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  trailing: Padding(
                    padding: const EdgeInsets.only(right: 16),
                    child: Text(
                      l.pageCount(pages.length),
                      style: TextStyle(color: context.secondaryLabel),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Container(
            width: double.infinity,
            color: context.accent.withValues(alpha: 0.12),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text(
              l.editorComingSoon,
              textAlign: TextAlign.center,
              style: TextStyle(color: context.accent, fontSize: 13),
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
              itemCount: pages.length,
              itemBuilder: (context, i) {
                final p = pages[i];
                final template =
                    PaperTemplate.values[p.template.clamp(
                      0,
                      PaperTemplate.values.length - 1,
                    )];
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 820),
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 24),
                      child: DecoratedBox(
                        decoration: const BoxDecoration(
                          boxShadow: [
                            BoxShadow(
                              color: Color(0x22000000),
                              blurRadius: 10,
                              offset: Offset(0, 3),
                            ),
                          ],
                        ),
                        child: AspectRatio(
                          aspectRatio: p.width / p.height,
                          child: RepaintBoundary(
                            child: CustomPaint(
                              painter: PaperPainter(
                                template: template,
                                pageSize: Size(p.width, p.height),
                                paperColor: Color(p.paperColor),
                                labels: labels,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
