import 'package:cupertino_ui/cupertino_ui.dart';

import '../../../core/theme.dart';

/// Navigationsleiste mit großer Überschrift.
///
/// Die Cupertino-Leiste blendet den großen Titel im Querformat aus
/// (iPhone-Verhalten). Auf dem iPad soll er wie bei iPadOS sichtbar bleiben,
/// daher wird er im Querformat als eigener Sliver ergänzt.
List<Widget> libraryHeaderSlivers(
  BuildContext context, {
  required String title,
  Widget? leading,
  Widget? trailing,
}) {
  final landscape = MediaQuery.orientationOf(context) == Orientation.landscape;
  final background = context.groupedBackground.withValues(alpha: 0.92);
  return [
    CupertinoSliverNavigationBar(
      largeTitle: Text(title),
      // Im Querformat steht der Titel groß im Inhalt – kein doppelter Titel.
      middle: landscape ? const SizedBox.shrink() : null,
      leading: leading,
      trailing: trailing,
      backgroundColor: background,
      border: null,
    ),
    if (landscape)
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 34,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.37,
              color: context.label,
            ),
          ),
        ),
      ),
  ];
}
