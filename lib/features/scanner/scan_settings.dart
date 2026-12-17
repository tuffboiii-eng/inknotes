import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/settings.dart';
import 'cv/enhance.dart';

/// Einstellungen des Scanners (lokal gespeichert).
class ScanSettings {
  const ScanSettings({
    this.autoCapture = true,
    this.filter = ScanFilter.inkOnly,
    this.systemScanner = true,
  });

  /// Automatisch auslösen, sobald ein Blatt ruhig erkannt ist.
  final bool autoCapture;

  /// Verbesserung für neue Aufnahmen.
  final ScanFilter filter;

  /// In der iPad-App Apples Dokumentenscanner verwenden (beste Qualität).
  final bool systemScanner;

  ScanSettings copyWith({
    bool? autoCapture,
    ScanFilter? filter,
    bool? systemScanner,
  }) => ScanSettings(
    autoCapture: autoCapture ?? this.autoCapture,
    filter: filter ?? this.filter,
    systemScanner: systemScanner ?? this.systemScanner,
  );
}

class ScanSettingsNotifier extends Notifier<ScanSettings> {
  @override
  ScanSettings build() {
    final p = ref.watch(sharedPrefsProvider);
    final f = p.getInt('scanner.filter') ?? ScanFilter.inkOnly.index;
    return ScanSettings(
      autoCapture: p.getBool('scanner.autoCapture') ?? true,
      filter: ScanFilter.values[f.clamp(0, ScanFilter.values.length - 1)],
      systemScanner: p.getBool('scanner.system') ?? true,
    );
  }

  void setAutoCapture(bool on) {
    ref.read(sharedPrefsProvider).setBool('scanner.autoCapture', on);
    state = state.copyWith(autoCapture: on);
  }

  void setFilter(ScanFilter f) {
    ref.read(sharedPrefsProvider).setInt('scanner.filter', f.index);
    state = state.copyWith(filter: f);
  }

  void setSystemScanner(bool on) {
    ref.read(sharedPrefsProvider).setBool('scanner.system', on);
    state = state.copyWith(systemScanner: on);
  }
}

final scanSettingsProvider =
    NotifierProvider<ScanSettingsNotifier, ScanSettings>(
      ScanSettingsNotifier.new,
    );
