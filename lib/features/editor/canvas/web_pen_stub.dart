import 'web_pen_types.dart';

export 'web_pen_types.dart';

/// Außerhalb des Browsers liefert Flutter die Stift-Ereignisse zuverlässig.
abstract final class WebPen {
  static bool get supported => false;
  static void add(PenListener l) {}
  static void remove(PenListener l) {}
}
