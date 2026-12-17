import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/haptics.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../cv/enhance.dart';
import '../scan_page.dart';
import 'scan_style.dart';

String scanFilterLabel(AppLocalizations l, ScanFilter f) => switch (f) {
  ScanFilter.auto => l.scanFilterAuto,
  ScanFilter.color => l.scanFilterColor,
  ScanFilter.grayscale => l.scanFilterGray,
  ScanFilter.blackWhite => l.scanFilterBW,
  ScanFilter.original => l.scanFilterOriginal,
  ScanFilter.inkOnly => l.scanFilterInk,
};

/// Prüfansicht: Seiten ansehen, verbessern, drehen, zuschneiden, neu
/// aufnehmen, löschen und sortieren.
class ScanReview extends StatefulWidget {
  const ScanReview({
    super.key,
    required this.pages,
    required this.initialIndex,
    required this.onMore,
    required this.onSave,
    required this.onRetake,
    required this.onCrop,
    required this.onChanged,
  });

  final List<ScanPage> pages;
  final int initialIndex;
  final VoidCallback onMore;
  final VoidCallback onSave;
  final ValueChanged<int> onRetake;
  final ValueChanged<int> onCrop;

  /// Seiten wurden geändert (gelöscht, sortiert, verarbeitet).
  final VoidCallback onChanged;

  @override
  State<ScanReview> createState() => _ScanReviewState();
}

class _ScanReviewState extends State<ScanReview> {
  late int _index = widget.initialIndex.clamp(0, widget.pages.length - 1);
  late final PageController _pager = PageController(initialPage: _index);
  bool _showOriginal = false;

  List<ScanPage> get _pages => widget.pages;

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  Future<void> _update(ScanPage p, void Function() change) async {
    change();
    setState(() => p.busy = true);
    await p.process();
    if (mounted) setState(() {});
    widget.onChanged();
  }

  void _select(int i) {
    setState(() => _index = i);
    _pager.animateToPage(
      i,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  void _delete() {
    Haptics.medium();
    final p = _pages.removeAt(_index);
    p.dispose();
    widget.onChanged();
    if (_pages.isEmpty) {
      widget.onMore();
      return;
    }
    setState(() => _index = _index.clamp(0, _pages.length - 1));
    _pager.jumpToPage(_index);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final busy = _pages.any((p) => p.busy);
    return ColoredBox(
      color: ScanColors.background,
      child: SafeArea(
        child: Column(
          children: [
            _topBar(l, busy),
            Expanded(child: _viewer(l)),
            _filters(l),
            _tools(l),
            _strip(l),
          ],
        ),
      ),
    );
  }

  Widget _topBar(AppLocalizations l, bool busy) {
    return SizedBox(
      height: 56,
      child: Row(
        children: [
          CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            onPressed: widget.onMore,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  LucideIcons.camera,
                  color: ScanColors.text,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  l.scanMore,
                  style: const TextStyle(color: ScanColors.text, fontSize: 16),
                ),
              ],
            ),
          ),
          Expanded(
            child: Text(
              l.scanPageOf(_index + 1, _pages.length),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: ScanColors.text,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
              color: ScanColors.blue,
              borderRadius: BorderRadius.circular(20),
              minimumSize: const Size(0, 36),
              onPressed: busy ? null : widget.onSave,
              child: Text(
                l.scanSaveCount(_pages.length),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _viewer(AppLocalizations l) {
    return PageView.builder(
      controller: _pager,
      itemCount: _pages.length,
      onPageChanged: (i) => setState(() => _index = i),
      itemBuilder: (context, i) {
        final p = _pages[i];
        final showOrig =
            _showOriginal && i == _index && p.sourcePreview != null;
        final img = showOrig ? p.sourcePreview : p.preview;
        return GestureDetector(
          onLongPressStart: (_) async {
            await p.loadSourcePreview();
            if (mounted) setState(() => _showOriginal = true);
          },
          onLongPressEnd: (_) => setState(() => _showOriginal = false),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (img != null)
                  Container(
                    decoration: const BoxDecoration(
                      boxShadow: [
                        BoxShadow(color: Color(0x66000000), blurRadius: 24),
                      ],
                    ),
                    child: RawImage(image: img, fit: BoxFit.contain),
                  ),
                if (p.busy)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xAA000000),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const CupertinoActivityIndicator(
                      color: Colors.white,
                      radius: 13,
                    ),
                  ),
                Positioned(
                  bottom: 6,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 200),
                    opacity: showOrig || !p.detected ? 1 : 0,
                    child: _pill(
                      showOrig ? l.scanFilterOriginal : l.scanNotDetected,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _pill(String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(
      color: const Color(0xCC000000),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Text(
      text,
      style: const TextStyle(color: Colors.white, fontSize: 13),
    ),
  );

  Widget _filters(AppLocalizations l) {
    final p = _pages[_index];
    return SizedBox(
      height: 46,
      child: Center(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              for (final f in kScanFilterOrder)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: GestureDetector(
                    onTap: p.filter == f || p.busy
                        ? null
                        : () {
                            Haptics.selection();
                            _update(p, () => p.filter = f);
                          },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: p.filter == f
                            ? ScanColors.blue
                            : ScanColors.surface,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Text(
                        scanFilterLabel(l, f),
                        style: TextStyle(
                          color: p.filter == f
                              ? Colors.white
                              : ScanColors.textMuted,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tools(AppLocalizations l) {
    final p = _pages[_index];
    Widget tool(IconData icon, String label, VoidCallback onTap) => Expanded(
      child: Tooltip(
        message: label,
        child: CupertinoButton(
          padding: const EdgeInsets.symmetric(vertical: 8),
          onPressed: p.busy ? null : onTap,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: ScanColors.text, size: 22),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: ScanColors.textMuted,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          tool(LucideIcons.rotateCcw, l.scanRotateLeft, () {
            Haptics.selection();
            _update(p, () => p.turns = (p.turns + 3) % 4);
          }),
          tool(LucideIcons.rotateCw, l.scanRotateRight, () {
            Haptics.selection();
            _update(p, () => p.turns = (p.turns + 1) % 4);
          }),
          tool(LucideIcons.crop, l.scanCrop, () => widget.onCrop(_index)),
          tool(
            LucideIcons.refreshCcw,
            l.scanRetake,
            () => widget.onRetake(_index),
          ),
          tool(LucideIcons.trash2, l.scanDelete, _delete),
        ],
      ),
    );
  }

  Widget _strip(AppLocalizations l) {
    return SizedBox(
      height: 96,
      child: Row(
        children: [
          Expanded(
            child: ReorderableListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
              buildDefaultDragHandles: false,
              itemCount: _pages.length,
              proxyDecorator: (child, _, _) =>
                  Material(color: Colors.transparent, child: child),
              onReorderItem: (from, to) {
                Haptics.selection();
                final current = _pages[_index];
                setState(() {
                  final p = _pages.removeAt(from);
                  _pages.insert(to, p);
                  _index = _pages.indexOf(current);
                });
                _pager.jumpToPage(_index);
                widget.onChanged();
              },
              itemBuilder: (context, i) {
                final p = _pages[i];
                final selected = i == _index;
                return ReorderableDelayedDragStartListener(
                  key: ValueKey(p.id),
                  index: i,
                  child: GestureDetector(
                    onTap: () => _select(i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: 58,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: selected
                                ? ScanColors.blue
                                : const Color(0x33FFFFFF),
                            width: selected ? 2.5 : 1,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              const ColoredBox(color: ScanColors.surface),
                              if (p.preview != null)
                                RawImage(image: p.preview, fit: BoxFit.contain),
                              Positioned(
                                left: 4,
                                bottom: 3,
                                child: Text(
                                  '${i + 1}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    shadows: [
                                      Shadow(
                                        color: Colors.black,
                                        blurRadius: 4,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 16, left: 4),
            child: Tooltip(
              message: l.scanMore,
              child: GestureDetector(
                onTap: widget.onMore,
                child: Container(
                  width: 58,
                  height: 80,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0x55FFFFFF)),
                  ),
                  child: const Icon(
                    LucideIcons.plus,
                    color: ScanColors.text,
                    size: 24,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
