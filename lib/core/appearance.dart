import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'settings.dart';

/// Vom Nutzer gewählte Farben der Oberfläche (Einstellungen → Anpassen).
@immutable
class Appearance {
  const Appearance({
    this.header = kDefaultHeader,
    this.accent = kDefaultAccent,
    this.workspace = kDefaultWorkspace,
    this.subBar = kDefaultSubBar,
    this.paper = kDefaultPaper,
  });

  /// Obere Leiste im Editor.
  final int header;

  /// Ausgewähltes Werkzeug, Regler, Schalter, Markierungen.
  final int accent;

  /// Hintergrund um das Papier.
  final int workspace;

  /// Schwebende Werkzeugleiste und Einstellungsfenster.
  final int subBar;

  /// Papierfarbe für neue Notizen und Schnellnotizen.
  final int paper;

  static const kDefaultHeader = 0xFF2A2140;
  static const kDefaultAccent = 0xFF4CC3BA;
  static const kDefaultWorkspace = 0xFF131316;
  static const kDefaultSubBar = 0xFF1D1E22;
  static const kDefaultPaper = 0xFFFBF6EA;

  bool get isDefault => this == const Appearance();

  Appearance copyWith({
    int? header,
    int? accent,
    int? workspace,
    int? subBar,
    int? paper,
  }) => Appearance(
    header: header ?? this.header,
    accent: accent ?? this.accent,
    workspace: workspace ?? this.workspace,
    subBar: subBar ?? this.subBar,
    paper: paper ?? this.paper,
  );

  @override
  bool operator ==(Object other) =>
      other is Appearance &&
      other.header == header &&
      other.accent == accent &&
      other.workspace == workspace &&
      other.subBar == subBar &&
      other.paper == paper;

  @override
  int get hashCode => Object.hash(header, accent, workspace, subBar, paper);
}

/// Vorgaben für die Auswahl in den Einstellungen.
const kHeaderPresets = <int>[
  0xFF2A2140, // Aubergine
  0xFF1F3A33, // Waldgrün
  0xFF143A44, // Petrol
  0xFF2B2D31, // Graphit
  0xFF1B2440, // Mitternacht
  0xFF431C26, // Weinrot
  0xFF3A2A1C, // Mokka
  0xFF33264F, // Indigo
];

const kAccentPresets = <int>[
  0xFF4CC3BA, // Türkis
  0xFFFF7A66, // Koralle
  0xFFB58CFF, // Flieder
  0xFFF2C14E, // Gold
  0xFF5AA9FF, // Himmelblau
  0xFF6CD48A, // Mint
  0xFFFF79B0, // Rosa
];

const kWorkspacePresets = <int>[
  0xFF131316, // Fast schwarz
  0xFF1E1F23, // Anthrazit
  0xFF101826, // Nachtblau
  0xFF1D1712, // Dunkles Holz
  0xFF2C2E33, // Schiefer
  0xFF3A3D44, // Grau
];

const kSubBarPresets = <int>[
  0xFF1D1E22, // Anthrazit
  0xFF2A2B31, // Grau
  0xFF241C33, // Pflaume
  0xFF16262A, // Tiefsee
  0xFF2B221B, // Espresso
];

const kNotepadPresets = <int>[
  0xFFFBF6EA, // Warmweiß
  0xFFFFFFFF, // Weiß
  0xFFFFF6CC, // Gelb (Notizblock)
  0xFFEFF3F6, // Kühlgrau
  0xFFEAF4E6, // Mintgrün
  0xFFFCEAEA, // Rosé
  0xFFE9EEFB, // Hellblau
  0xFF26282C, // Dunkel
];

class AppearanceNotifier extends Notifier<Appearance> {
  @override
  Appearance build() {
    final p = ref.watch(sharedPrefsProvider);
    int read(String k, int d) => p.getInt('appearance.$k') ?? d;
    return Appearance(
      header: read('header', Appearance.kDefaultHeader),
      accent: read('accent', Appearance.kDefaultAccent),
      workspace: read('workspace', Appearance.kDefaultWorkspace),
      subBar: read('subBar', Appearance.kDefaultSubBar),
      paper: read('paper', Appearance.kDefaultPaper),
    );
  }

  void _save(Appearance a) {
    final p = ref.read(sharedPrefsProvider);
    p.setInt('appearance.header', a.header);
    p.setInt('appearance.accent', a.accent);
    p.setInt('appearance.workspace', a.workspace);
    p.setInt('appearance.subBar', a.subBar);
    p.setInt('appearance.paper', a.paper);
    state = a;
  }

  void update(Appearance Function(Appearance) change) => _save(change(state));

  void reset() => _save(const Appearance());
}

final appearanceProvider = NotifierProvider<AppearanceNotifier, Appearance>(
  AppearanceNotifier.new,
);
