import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/settings.dart';
import 'cv/enhance.dart';

/// Einstellungen des Scanners (lokal gespeichert).
class ScanSettings {
  const ScanSettings({
    this.autoCapture = true,
    this.filter = ScanFilter.inkOnly,
  });

  /// Automatisch auslösen, sobald ein Blatt ruhig erkannt ist.
  final bool autoCapture;

  /// Verbesserung für neue Aufnahmen.
  final ScanFilter filter;
}

class ScanSettingsNotifier extends Notifier<ScanSettings> {
  @override
  ScanSettings build() {
    final p = ref.watch(sharedPrefsProvider);
    final f = p.getInt('scanner.filter') ?? ScanFilter.inkOnly.index;
    return ScanSettings(
      autoCapture: p.getBool('scanner.autoCapture') ?? true,
      filter: ScanFilter.values[f.clamp(0, ScanFilter.values.length - 1)],
    );
  }

  void setAutoCapture(bool on) {
    ref.read(sharedPrefsProvider).setBool('scanner.autoCapture', on);
    state = ScanSettings(autoCapture: on, filter: state.filter);
  }

  void setFilter(ScanFilter f) {
    ref.read(sharedPrefsProvider).setInt('scanner.filter', f.index);
    state = ScanSettings(autoCapture: state.autoCapture, filter: f);
  }
}

final scanSettingsProvider =
    NotifierProvider<ScanSettingsNotifier, ScanSettings>(
      ScanSettingsNotifier.new,
    );
