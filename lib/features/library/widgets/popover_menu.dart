import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/haptics.dart';
import '../../../core/theme.dart';

/// Eintrag eines Popover-Menüs.
class MenuAction {
  const MenuAction({
    required this.label,
    required this.icon,
    required this.onSelected,
    this.destructive = false,
    this.checked = false,
    this.dividerBefore = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onSelected;
  final bool destructive;
  final bool checked;
  final bool dividerBefore;
}

/// Zeigt ein iPadOS-artiges Popover-Menü neben dem Widget von [anchor].
Future<void> showPopoverMenu(
  BuildContext anchor,
  List<MenuAction> actions, {
  Offset? globalPosition,
}) async {
  Haptics.light();
  final overlay = Overlay.of(anchor).context.findRenderObject()! as RenderBox;
  final RelativeRect position;
  if (globalPosition != null) {
    final local = overlay.globalToLocal(globalPosition);
    position = RelativeRect.fromRect(
      local & const Size(1, 1),
      Offset.zero & overlay.size,
    );
  } else {
    final box = anchor.findRenderObject()! as RenderBox;
    final topLeft = box.localToGlobal(Offset.zero, ancestor: overlay);
    position = RelativeRect.fromRect(
      Rect.fromLTWH(
        topLeft.dx,
        topLeft.dy + box.size.height + 4,
        box.size.width,
        0,
      ),
      Offset.zero & overlay.size,
    );
  }

  final dark = anchor.isDark;
  final entries = <PopupMenuEntry<int>>[];
  for (var i = 0; i < actions.length; i++) {
    final a = actions[i];
    if (a.dividerBefore && entries.isNotEmpty) {
      entries.add(const PopupMenuDivider(height: 8));
    }
    final color = a.destructive
        ? AppColors.destructive
        : (dark ? Colors.white : Colors.black);
    entries.add(
      PopupMenuItem<int>(
        value: i,
        height: 44,
        child: SizedBox(
          width: 230,
          child: Row(
            children: [
              SizedBox(
                width: 22,
                child: a.checked
                    ? Icon(CupertinoIcons.checkmark_alt, size: 18, color: color)
                    : null,
              ),
              Expanded(
                child: Text(
                  a.label,
                  style: TextStyle(fontSize: 16, color: color),
                ),
              ),
              Icon(a.icon, size: 20, color: color),
            ],
          ),
        ),
      ),
    );
  }

  final selected = await showMenu<int>(
    context: anchor,
    position: position,
    items: entries,
    popUpAnimationStyle: AnimationStyle(
      duration: const Duration(milliseconds: 180),
      reverseDuration: const Duration(milliseconds: 120),
    ),
  );
  if (selected != null) {
    Haptics.selection();
    actions[selected].onSelected();
  }
}

/// Textfeld-Dialog (z. B. Umbenennen, Neuer Ordner).
Future<String?> showTextInputDialog(
  BuildContext context, {
  required String title,
  required String initial,
  required String confirmLabel,
  required String cancelLabel,
  String? placeholder,
}) {
  final controller = TextEditingController(text: initial)
    ..selection = TextSelection(baseOffset: 0, extentOffset: initial.length);
  return showCupertinoDialog<String>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) {
      void submit() {
        final v = controller.text.trim();
        Navigator.of(ctx).pop(v.isEmpty ? null : v);
      }

      return CupertinoAlertDialog(
        title: Text(title),
        content: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: CupertinoTextField(
            controller: controller,
            autofocus: true,
            placeholder: placeholder,
            clearButtonMode: OverlayVisibilityMode.editing,
            onSubmitted: (_) => submit(),
          ),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(cancelLabel),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: submit,
            child: Text(confirmLabel),
          ),
        ],
      );
    },
  );
}

/// Bestätigungsdialog für destruktive Aktionen.
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  required String cancelLabel,
}) async {
  final result = await showCupertinoDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => CupertinoAlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        CupertinoDialogAction(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(cancelLabel),
        ),
        CupertinoDialogAction(
          isDestructiveAction: true,
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Zeigt [child] auf dem iPad als zentriertes Formular-Blatt,
/// auf dem iPhone als Bottom-Sheet.
Future<T?> showFormSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  double maxWidth = 620,
  double maxHeight = 760,
}) {
  final size = MediaQuery.sizeOf(context);
  if (size.shortestSide >= 600) {
    return showGeneralDialog<T>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'sheet',
      barrierColor: Colors.black.withValues(alpha: 0.25),
      transitionDuration: const Duration(milliseconds: 320),
      pageBuilder: (ctx, a1, a2) => SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: maxWidth,
              maxHeight: (size.height - 80).clamp(300, maxHeight),
            ),
            child: Material(
              color: ctx.isDark
                  ? AppColors.surfaceDark
                  : AppColors.groupedLight,
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: builder(ctx),
            ),
          ),
        ),
      ),
      transitionBuilder: (ctx, anim, _, child) {
        final curved = CurvedAnimation(
          parent: anim,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeIn,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween(
              begin: const Offset(0, 0.08),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
    ),
    clipBehavior: Clip.antiAlias,
    builder: (ctx) =>
        FractionallySizedBox(heightFactor: 0.94, child: builder(ctx)),
  );
}

/// Kopfzeile eines Formular-Blatts: Abbrechen | Titel | Aktion.
class SheetHeader extends StatelessWidget {
  const SheetHeader({
    super.key,
    required this.title,
    this.leading,
    this.trailing,
  });

  final String title;
  final Widget? leading;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: context.separator, width: 0.5),
        ),
      ),
      child: NavigationToolbar(
        leading: leading,
        middle: Text(
          title,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
        trailing: trailing,
      ),
    );
  }
}

/// Floating-Hinweis am unteren Rand, optional mit „Widerrufen“.
void showToast(
  BuildContext context,
  String message, {
  String? actionLabel,
  VoidCallback? onAction,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text(message),
      behavior: SnackBarBehavior.floating,
      width: (MediaQuery.sizeOf(context).width - 32).clamp(200, 420),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      duration: const Duration(seconds: 4),
      action: actionLabel == null
          ? null
          : SnackBarAction(label: actionLabel, onPressed: onAction ?? () {}),
    ),
  );
}
