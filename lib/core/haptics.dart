import 'package:flutter/services.dart';

/// Zentrale Haptik – auf dem iPad mit Taptic-fähiger Hardware spürbar,
/// im Browser wirkungslos.
abstract final class Haptics {
  static void selection() => HapticFeedback.selectionClick();
  static void light() => HapticFeedback.lightImpact();
  static void medium() => HapticFeedback.mediumImpact();
  static void heavy() => HapticFeedback.heavyImpact();
}
