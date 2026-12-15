import 'dart:ui';

/// Papiervorlagen für Seiten. Der Index wird in der Datenbank gespeichert –
/// neue Werte daher nur am Ende anhängen.
enum PaperTemplate {
  blank,
  lined,
  grid,
  dotted,
  planner,
  cornell,
  legalPad,
  todo,
  monthly,
  music,

  /// Titelseite: zeigt das Cover des Notizbuchs.
  cover,

  // Seit dem Redesign (Index wird gespeichert – nur am Ende erweitern)
  smallGrid,
  largeGrid,
  wideRuled;

  bool get isCover => this == PaperTemplate.cover;

  /// Vorlagen, die man als Papier auswählen kann (ohne Cover).
  static const selectable = [
    blank,
    lined,
    wideRuled,
    grid,
    smallGrid,
    largeGrid,
    dotted,
    legalPad,
    cornell,
    planner,
    monthly,
    todo,
    music,
  ];
}

/// Gruppen für die Vorlagen-Galerie.
enum TemplateGroup {
  basic([
    PaperTemplate.blank,
    PaperTemplate.lined,
    PaperTemplate.wideRuled,
    PaperTemplate.grid,
    PaperTemplate.smallGrid,
    PaperTemplate.largeGrid,
    PaperTemplate.dotted,
    PaperTemplate.legalPad,
    PaperTemplate.cornell,
  ]),
  planning([PaperTemplate.planner, PaperTemplate.monthly, PaperTemplate.todo]),
  music([PaperTemplate.music]);

  const TemplateGroup(this.templates);
  final List<PaperTemplate> templates;
}

/// Papierformate in PDF-Punkten (1 pt = 1/72 Zoll).
enum PaperFormat {
  a4Portrait(595.28, 841.89),
  a4Landscape(841.89, 595.28),
  letterPortrait(612, 792),
  a5Portrait(419.53, 595.28);

  const PaperFormat(this.width, this.height);
  final double width;
  final double height;
  Size get size => Size(width, height);
}

/// Prozedurale Cover-Muster (eigene Gestaltung, keine fremden Assets).
enum CoverPattern { plain, linen, stripes, dots, waves, grid }

/// Sortierung der Bibliothek.
enum SortMode { modified, created, title }

/// Farbpalette für Cover und Ordner.
const List<Color> kCoverColors = [
  Color(0xFF2F3B52), // Nachtblau
  Color(0xFF3E6FD8), // Blau
  Color(0xFF2E8B7A), // Petrol
  Color(0xFF5A9E4B), // Grün
  Color(0xFFE0A030), // Senf
  Color(0xFFE0663D), // Orange
  Color(0xFFC94661), // Himbeere
  Color(0xFF8A5CC7), // Violett
  Color(0xFF8B6B4E), // Leder
  Color(0xFF6E7781), // Schiefer
];

/// Papierfarben: Weiß, Creme, Gelb, Grau, Dunkel.
const List<Color> kPaperColors = [
  Color(0xFFFFFFFF),
  Color(0xFFFBF6EA),
  Color(0xFFFFF6CC),
  Color(0xFFEFF3F6),
  Color(0xFF26282C),
];
