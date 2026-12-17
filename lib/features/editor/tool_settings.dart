import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/settings.dart';
import 'ink/stroke.dart';

/// Aktives Werkzeug im Editor.
/// Index wird gespeichert – nur am Ende erweitern.
enum EditorTool {
  pen,
  highlighter,
  eraser,
  lasso,
  shape,
  text,

  /// Laserpointer: leuchtende Spur, die nach kurzer Zeit verschwindet.
  laser,

  /// Hand: Stift verschiebt die Seite statt zu schreiben.
  hand;

  /// Werkzeuge, die mit der Stift-Farbpalette arbeiten.
  bool get usesPenColors =>
      this == pen || this == shape || this == text || this == lasso;

  /// Werkzeuge, die Inhalte erzeugen oder verändern.
  bool get edits => this != laser && this != hand;
}

/// Was der Radierer entfernt. Index wird gespeichert – nur am Ende erweitern.
enum EraserMode {
  /// ganze Striche
  stroke,

  /// nur berührte Bereiche (Pixel-Radierer, teilt Striche)
  area,

  /// Objekte: Bilder, Textfelder, Formen, Sticker
  object,
}

/// Formen des Formen-Werkzeugs. Index wird gespeichert – nur am Ende erweitern.
enum ShapeTool {
  /// Freihand zeichnen, wird automatisch erkannt
  auto,
  line,
  arrow,
  rectangle,
  roundedRect,
  ellipse,
  triangle,
  polygon,
}

/// Schriften für Textfelder (Systemschriften, keine Downloads).
enum TextFont {
  sans(null, 'Aa'),
  serif('Georgia', 'Aa'),
  mono('Courier New', 'Aa'),
  rounded('Avenir Next', 'Aa');

  const TextFont(this.family, this.sample);
  final String? family;
  final String sample;

  /// Ausweichschriften, falls die Schrift fehlt (z. B. im Browser).
  List<String> get fallback => switch (this) {
    TextFont.sans => const ['Helvetica Neue', 'Arial', 'sans-serif'],
    TextFont.serif => const ['Times New Roman', 'Times', 'serif'],
    TextFont.mono => const ['Menlo', 'Courier', 'monospace'],
    TextFont.rounded => const ['Avenir', 'Helvetica Neue', 'sans-serif'],
  };
}

/// Schriftgrößen-Vorgaben für Textfelder (Punkte).
const kTextSizes = <double>[12, 14, 18, 24, 32, 48];

/// Farbpalette für die Farbauswahl (eigene Zusammenstellung).
const kInkPalette = <int>[
  0xFF000000,
  0xFF3A3A3C,
  0xFF8E8E93,
  0xFFFFFFFF,
  0xFF5B3A29,
  0xFF9C6B3F,
  0xFF1F5FD9,
  0xFF2D8CFF,
  0xFF4FC3F7,
  0xFF00897B,
  0xFF2E9E5B,
  0xFF8BC34A,
  0xFFD93A3A,
  0xFFFF6B5E,
  0xFFFF9500,
  0xFFFFC400,
  0xFFE91E63,
  0xFF9C27B0,
  0xFF5E35B1,
  0xFF3949AB,
  0xFF006064,
  0xFF827717,
  0xFFBF360C,
  0xFF880E4F,
];

const kHighlighterPalette = <int>[
  0xFFFFE04D,
  0xFFFFF176,
  0xFF9CF08E,
  0xFF7FE3D2,
  0xFF8EC9FF,
  0xFFB9A6FF,
  0xFFFF9ECF,
  0xFFFFB38A,
  0xFFFF8A80,
  0xFFD7CCC8,
  0xFFB0BEC5,
  0xFFE6EE9C,
];

const kLaserPalette = <int>[
  0xFFFF3B30,
  0xFFFF9500,
  0xFF34C759,
  0xFF0A84FF,
  0xFFBF5AF2,
];

@immutable
class ToolSettings {
  const ToolSettings({
    this.tool = EditorTool.pen,
    this.penType = PenType.ballpoint,
    this.penColors = const [0xFF000000, 0xFF1F5FD9, 0xFFD93A3A],
    this.penColorIndex = 0,
    this.penWidths = const [1.2, 2.0, 3.4],
    this.penWidthIndex = 1,
    this.highlighterColors = const [0xFFFFE04D, 0xFF9CF08E, 0xFFFF9ECF],
    this.highlighterColorIndex = 0,
    this.highlighterWidths = const [8, 14, 22],
    this.highlighterWidthIndex = 1,
    this.highlighterOpacity = 0.4,
    this.highlighterStraight = false,
    this.eraserMode = EraserMode.area,
    this.eraserSizes = const [6, 14, 30],
    this.eraserSizeIndex = 1,
    this.erasePen = true,
    this.eraseHighlighter = true,
    this.fingerDrawing = false,
    this.textSize = 18,
    this.textBold = false,
    this.textItalic = false,
    this.textUnderline = false,
    this.textAlign = 0,
    this.textFont = TextFont.sans,
    this.textBackground = 0,
    this.recentColors = const [],
    this.favoriteColors = const [],
    this.shapeTool = ShapeTool.auto,
    this.shapeFill = 0,
    this.holdToShape = true,
    this.scribbleErase = true,
    this.laserColor = 0xFFFF3B30,
    this.laserSizes = const [4, 6, 10],
    this.laserSizeIndex = 1,
    this.shapeWidths = const [1.2, 2.0, 3.4],
    this.shapeWidthIndex = 1,
    this.readOnly = false,
    this.hiddenTools = const {},
  });

  final EditorTool tool;
  final PenType penType;
  final List<int> penColors;
  final int penColorIndex;
  final List<double> penWidths;
  final int penWidthIndex;
  final List<int> highlighterColors;
  final int highlighterColorIndex;
  final List<double> highlighterWidths;
  final int highlighterWidthIndex;

  /// Deckkraft des Textmarkers (0.15 … 0.8).
  final double highlighterOpacity;

  /// Textmarker zeichnet gerade Linien (Anfang → Ende).
  final bool highlighterStraight;

  final EraserMode eraserMode;
  final List<double> eraserSizes;
  final int eraserSizeIndex;

  /// Radierer entfernt Stift-Striche (inkl. Formen) bzw. Textmarker.
  final bool erasePen;
  final bool eraseHighlighter;

  /// Erlaubt Zeichnen mit dem Finger (sonst verschiebt der Finger nur).
  final bool fingerDrawing;

  final double textSize;
  final bool textBold;
  final bool textItalic;
  final bool textUnderline;

  /// 0 = links, 1 = mittig, 2 = rechts
  final int textAlign;
  final TextFont textFont;

  /// Hintergrund der Textbox (0 = keiner).
  final int textBackground;

  /// Zuletzt benutzte und gespeicherte Farben (für alle Werkzeuge).
  final List<int> recentColors;
  final List<int> favoriteColors;

  final ShapeTool shapeTool;

  /// Füllfarbe für Formen (0 = ohne Füllung, sonst ARGB inkl. Deckkraft).
  final int shapeFill;

  /// Stift kurz halten am Ende → saubere Form (Linie, Kreis, Rechteck …).
  final bool holdToShape;

  /// Hin-und-her-Kritzeln über Geschriebenem löscht es.
  final bool scribbleErase;

  final int laserColor;
  final List<double> laserSizes;
  final int laserSizeIndex;

  /// Konturstärken des Formen-Werkzeugs (eigene Vorgaben, getrennt vom Stift).
  final List<double> shapeWidths;
  final int shapeWidthIndex;

  /// Nur lesen: keine Eingaben auf der Seite (Zoomen/Blättern geht weiter).
  final bool readOnly;

  /// In der Werkzeugleiste ausgeblendete Werkzeuge (Namen, siehe
  /// [ToolbarItem]).
  final Set<String> hiddenTools;

  int get penColor => penColors[penColorIndex.clamp(0, penColors.length - 1)];
  double get penWidth => penWidths[penWidthIndex.clamp(0, 2)];
  int get highlighterColor =>
      highlighterColors[highlighterColorIndex.clamp(
        0,
        highlighterColors.length - 1,
      )];
  double get highlighterWidth =>
      highlighterWidths[highlighterWidthIndex.clamp(0, 2)];
  double get eraserRadius => eraserSizes[eraserSizeIndex.clamp(0, 2)];
  double get laserSize => laserSizes[laserSizeIndex.clamp(0, 2)];
  double get shapeWidth => shapeWidths[shapeWidthIndex.clamp(0, 2)];

  ToolSettings copyWith({
    EditorTool? tool,
    PenType? penType,
    List<int>? penColors,
    int? penColorIndex,
    List<double>? penWidths,
    int? penWidthIndex,
    List<int>? highlighterColors,
    int? highlighterColorIndex,
    List<double>? highlighterWidths,
    int? highlighterWidthIndex,
    double? highlighterOpacity,
    bool? highlighterStraight,
    EraserMode? eraserMode,
    List<double>? eraserSizes,
    int? eraserSizeIndex,
    bool? erasePen,
    bool? eraseHighlighter,
    bool? fingerDrawing,
    double? textSize,
    bool? textBold,
    bool? textItalic,
    bool? textUnderline,
    int? textAlign,
    TextFont? textFont,
    int? textBackground,
    List<int>? recentColors,
    List<int>? favoriteColors,
    ShapeTool? shapeTool,
    int? shapeFill,
    bool? holdToShape,
    bool? scribbleErase,
    int? laserColor,
    List<double>? laserSizes,
    int? laserSizeIndex,
    List<double>? shapeWidths,
    int? shapeWidthIndex,
    bool? readOnly,
    Set<String>? hiddenTools,
  }) => ToolSettings(
    tool: tool ?? this.tool,
    penType: penType ?? this.penType,
    penColors: penColors ?? this.penColors,
    penColorIndex: penColorIndex ?? this.penColorIndex,
    penWidths: penWidths ?? this.penWidths,
    penWidthIndex: penWidthIndex ?? this.penWidthIndex,
    highlighterColors: highlighterColors ?? this.highlighterColors,
    highlighterColorIndex: highlighterColorIndex ?? this.highlighterColorIndex,
    highlighterWidths: highlighterWidths ?? this.highlighterWidths,
    highlighterWidthIndex: highlighterWidthIndex ?? this.highlighterWidthIndex,
    highlighterOpacity: highlighterOpacity ?? this.highlighterOpacity,
    highlighterStraight: highlighterStraight ?? this.highlighterStraight,
    eraserMode: eraserMode ?? this.eraserMode,
    eraserSizes: eraserSizes ?? this.eraserSizes,
    eraserSizeIndex: eraserSizeIndex ?? this.eraserSizeIndex,
    erasePen: erasePen ?? this.erasePen,
    eraseHighlighter: eraseHighlighter ?? this.eraseHighlighter,
    fingerDrawing: fingerDrawing ?? this.fingerDrawing,
    textSize: textSize ?? this.textSize,
    textBold: textBold ?? this.textBold,
    textItalic: textItalic ?? this.textItalic,
    textUnderline: textUnderline ?? this.textUnderline,
    textAlign: textAlign ?? this.textAlign,
    textFont: textFont ?? this.textFont,
    textBackground: textBackground ?? this.textBackground,
    recentColors: recentColors ?? this.recentColors,
    favoriteColors: favoriteColors ?? this.favoriteColors,
    shapeTool: shapeTool ?? this.shapeTool,
    shapeFill: shapeFill ?? this.shapeFill,
    holdToShape: holdToShape ?? this.holdToShape,
    scribbleErase: scribbleErase ?? this.scribbleErase,
    laserColor: laserColor ?? this.laserColor,
    laserSizes: laserSizes ?? this.laserSizes,
    laserSizeIndex: laserSizeIndex ?? this.laserSizeIndex,
    shapeWidths: shapeWidths ?? this.shapeWidths,
    shapeWidthIndex: shapeWidthIndex ?? this.shapeWidthIndex,
    readOnly: readOnly ?? this.readOnly,
    hiddenTools: hiddenTools ?? this.hiddenTools,
  );

  Map<String, Object> toJson() => {
    'tool': tool.index,
    'penType': penType.index,
    'penColors': penColors,
    'penColorIndex': penColorIndex,
    'penWidths': penWidths,
    'penWidthIndex': penWidthIndex,
    'hlColors': highlighterColors,
    'hlColorIndex': highlighterColorIndex,
    'hlWidths': highlighterWidths,
    'hlWidthIndex': highlighterWidthIndex,
    'hlOpacity': highlighterOpacity,
    'hlStraight': highlighterStraight,
    'eraserMode': eraserMode.index,
    'eraserV2': true,
    'eraserSizes': eraserSizes,
    'eraserSizeIndex': eraserSizeIndex,
    'erasePen': erasePen,
    'eraseHighlighter': eraseHighlighter,
    'fingerDrawing': fingerDrawing,
    'textSizeValue': textSize,
    'textBold': textBold,
    'textItalic': textItalic,
    'textUnderline': textUnderline,
    'textAlign': textAlign,
    'textFont': textFont.index,
    'textBackground': textBackground,
    'recentColors': recentColors,
    'favoriteColors': favoriteColors,
    'shapeTool': shapeTool.index,
    'shapeFill': shapeFill,
    'holdToShape': holdToShape,
    'scribbleErase': scribbleErase,
    'laserColor': laserColor,
    'laserSizes': laserSizes,
    'laserSizeIndex': laserSizeIndex,
    'shapeWidths': shapeWidths,
    'shapeWidthIndex': shapeWidthIndex,
    'readOnly': readOnly,
    'hiddenTools': hiddenTools.toList(),
  };

  static ToolSettings fromJson(Map<String, dynamic> j) {
    const d = ToolSettings();
    List<int> ints(Object? v, List<int> def, {bool allowEmpty = false}) =>
        v is List && (allowEmpty || v.isNotEmpty)
        ? v.map((e) => (e as num).toInt()).toList()
        : def;
    List<double> doubles(Object? v, List<double> def) =>
        v is List && v.length == 3
        ? v.map((e) => (e as num).toDouble()).toList()
        : def;
    int idx(Object? v, int def, int len) =>
        v is num ? v.toInt().clamp(0, len - 1) : def;
    double num_(Object? v, double def, double lo, double hi) =>
        v is num ? v.toDouble().clamp(lo, hi) : def;
    // Ältere Versionen speicherten nur eine von drei Größen.
    final oldTextSize = j['textSizeIndex'];
    return ToolSettings(
      tool: EditorTool.values[idx(j['tool'], 0, EditorTool.values.length)],
      penType: PenType.values[idx(j['penType'], 1, PenType.values.length)],
      penColors: ints(j['penColors'], d.penColors),
      penColorIndex: idx(j['penColorIndex'], 0, 99),
      penWidths: doubles(j['penWidths'], d.penWidths),
      penWidthIndex: idx(j['penWidthIndex'], 1, 3),
      highlighterColors: ints(j['hlColors'], d.highlighterColors),
      highlighterColorIndex: idx(j['hlColorIndex'], 0, 99),
      highlighterWidths: doubles(j['hlWidths'], d.highlighterWidths),
      highlighterWidthIndex: idx(j['hlWidthIndex'], 1, 3),
      highlighterOpacity: num_(j['hlOpacity'], 0.4, 0.15, 0.8),
      highlighterStraight: j['hlStraight'] == true,
      // Früher war „ganze Striche“ voreingestellt – einmalig auf den
      // Bereichs-Radierer umstellen, danach gilt die eigene Wahl.
      eraserMode: j['eraserV2'] == true
          ? EraserMode.values[idx(
              j['eraserMode'],
              EraserMode.area.index,
              EraserMode.values.length,
            )]
          : EraserMode.area,
      eraserSizes: doubles(j['eraserSizes'], d.eraserSizes),
      eraserSizeIndex: idx(j['eraserSizeIndex'], 1, 3),
      erasePen: j['erasePen'] != false,
      eraseHighlighter: j['eraseHighlighter'] != false,
      fingerDrawing: j['fingerDrawing'] == true,
      textSize: j['textSizeValue'] is num
          ? num_(j['textSizeValue'], 18, 8, 96)
          : (oldTextSize is num
                ? const [14.0, 20.0, 30.0][oldTextSize.toInt().clamp(0, 2)]
                : 18),
      textBold: j['textBold'] == true,
      textItalic: j['textItalic'] == true,
      textUnderline: j['textUnderline'] == true,
      textAlign: idx(j['textAlign'], 0, 3),
      textFont: TextFont.values[idx(j['textFont'], 0, TextFont.values.length)],
      textBackground: (j['textBackground'] as num?)?.toInt() ?? 0,
      recentColors: ints(j['recentColors'], const [], allowEmpty: true),
      favoriteColors: ints(j['favoriteColors'], const [], allowEmpty: true),
      shapeTool:
          ShapeTool.values[idx(j['shapeTool'], 0, ShapeTool.values.length)],
      shapeFill: (j['shapeFill'] as num?)?.toInt() ?? 0,
      holdToShape: j['holdToShape'] != false,
      scribbleErase: j['scribbleErase'] != false,
      laserColor: (j['laserColor'] as num?)?.toInt() ?? d.laserColor,
      // Früher gab es nur eine Lasergröße: als mittlere Vorgabe übernehmen.
      laserSizes: j['laserSizes'] != null
          ? doubles(j['laserSizes'], d.laserSizes)
          : (j['laserSize'] is num
                ? [4, num_(j['laserSize'], 6, 2, 20), 10]
                : d.laserSizes),
      laserSizeIndex: idx(j['laserSizeIndex'], 1, 3),
      // Formen benutzten früher die Stiftstärken.
      shapeWidths: doubles(j['shapeWidths'] ?? j['penWidths'], d.shapeWidths),
      shapeWidthIndex: idx(j['shapeWidthIndex'] ?? j['penWidthIndex'], 1, 3),
      readOnly: j['readOnly'] == true,
      hiddenTools: {
        for (final e in (j['hiddenTools'] as List? ?? const [])) '$e',
      },
    );
  }
}

/// Einträge der Werkzeugleiste (in dieser Reihenfolge).
enum ToolbarItem {
  pen,
  highlighter,
  eraser,
  lasso,
  shape,
  image,
  text,
  elements,
  laser,
  hand,

  /// Zubehör (Lineal, Zoom-Ansicht, Aufnahme, Zeitmesser).
  accessories;

  /// Immer sichtbar (nicht ausblendbar).
  bool get required => this == pen || this == eraser;
}

class ToolSettingsNotifier extends Notifier<ToolSettings> {
  static const _key = 'toolSettings';

  @override
  ToolSettings build() {
    ref.onDispose(() {
      if (_saveTimer?.isActive ?? false) {
        _saveTimer!.cancel();
        _save();
      }
    });
    final raw = ref.watch(sharedPrefsProvider).getString(_key);
    if (raw == null) return const ToolSettings();
    try {
      return ToolSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const ToolSettings();
    }
  }

  Timer? _saveTimer;

  /// Ändert die Einstellungen sofort; gespeichert wird kurz danach (beim
  /// Ziehen eines Reglers nicht bei jedem Schritt).
  void update(ToolSettings Function(ToolSettings s) change) {
    state = change(state);
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 250), _save);
  }

  void _save() =>
      ref.read(sharedPrefsProvider).setString(_key, jsonEncode(state.toJson()));

  void selectTool(EditorTool t) => update((s) => s.copyWith(tool: t));

  void setPenType(PenType t) => update((s) => s.copyWith(penType: t));

  /// Setzt die Farbe des aktuellen Platzes (Stift bzw. Textmarker).
  void replaceColor(int color) => update((s) {
    final recent = _withRecent(s.recentColors, color);
    if (s.tool == EditorTool.highlighter) {
      final c = [...s.highlighterColors];
      c[s.highlighterColorIndex.clamp(0, c.length - 1)] = color;
      return s.copyWith(highlighterColors: c, recentColors: recent);
    }
    if (s.tool == EditorTool.laser) {
      return s.copyWith(laserColor: color, recentColors: recent);
    }
    final c = [...s.penColors];
    c[s.penColorIndex.clamp(0, c.length - 1)] = color;
    return s.copyWith(penColors: c, recentColors: recent);
  });

  static List<int> _withRecent(List<int> recent, int color) {
    final r = [color, ...recent.where((c) => c != color)];
    return r.length > 10 ? r.sublist(0, 10) : r;
  }

  /// Fügt einen Farbplatz hinzu (max. 8) und wählt ihn aus.
  void addColor(int color) => update((s) {
    final recent = _withRecent(s.recentColors, color);
    if (s.tool == EditorTool.highlighter) {
      final c = [...s.highlighterColors, color];
      if (c.length > 8) c.removeAt(0);
      return s.copyWith(
        highlighterColors: c,
        highlighterColorIndex: c.length - 1,
        recentColors: recent,
      );
    }
    final c = [...s.penColors, color];
    if (c.length > 8) c.removeAt(0);
    return s.copyWith(
      penColors: c,
      penColorIndex: c.length - 1,
      recentColors: recent,
    );
  });

  void removeColorAt(int index) => update((s) {
    if (s.tool == EditorTool.highlighter) {
      if (s.highlighterColors.length <= 1) return s;
      final c = [...s.highlighterColors]..removeAt(index);
      return s.copyWith(highlighterColors: c, highlighterColorIndex: 0);
    }
    if (s.penColors.length <= 1) return s;
    final c = [...s.penColors]..removeAt(index);
    return s.copyWith(penColors: c, penColorIndex: 0);
  });

  void toggleFavorite(int color) => update((s) {
    final f = [...s.favoriteColors];
    f.contains(color) ? f.remove(color) : f.add(color);
    return s.copyWith(favoriteColors: f.length > 16 ? f.sublist(0, 16) : f);
  });

  void selectColorIndex(int i) => update(
    (s) => s.tool == EditorTool.highlighter
        ? s.copyWith(highlighterColorIndex: i)
        : s.copyWith(penColorIndex: i),
  );

  void selectWidthIndex(int i) => update(
    (s) => switch (s.tool) {
      EditorTool.highlighter => s.copyWith(highlighterWidthIndex: i),
      EditorTool.eraser => s.copyWith(eraserSizeIndex: i),
      EditorTool.shape => s.copyWith(shapeWidthIndex: i),
      EditorTool.laser => s.copyWith(laserSizeIndex: i),
      _ => s.copyWith(penWidthIndex: i),
    },
  );

  void setWidthValue(int i, double v) => update((s) {
    switch (s.tool) {
      case EditorTool.highlighter:
        return s.copyWith(highlighterWidths: [...s.highlighterWidths]..[i] = v);
      case EditorTool.eraser:
        return s.copyWith(eraserSizes: [...s.eraserSizes]..[i] = v);
      case EditorTool.shape:
        return s.copyWith(shapeWidths: [...s.shapeWidths]..[i] = v);
      case EditorTool.laser:
        return s.copyWith(laserSizes: [...s.laserSizes]..[i] = v);
      default:
        return s.copyWith(penWidths: [...s.penWidths]..[i] = v);
    }
  });

  void setEraserMode(EraserMode m) => update((s) => s.copyWith(eraserMode: m));

  void setFingerDrawing(bool v) => update((s) => s.copyWith(fingerDrawing: v));

  void setTextBold(bool v) => update((s) => s.copyWith(textBold: v));

  void setReadOnly(bool v) => update((s) => s.copyWith(readOnly: v));

  void setToolVisible(ToolbarItem item, bool visible) => update((s) {
    final h = {...s.hiddenTools};
    visible ? h.remove(item.name) : h.add(item.name);
    return s.copyWith(hiddenTools: h);
  });
}

final toolSettingsProvider =
    NotifierProvider<ToolSettingsNotifier, ToolSettings>(
      ToolSettingsNotifier.new,
    );
