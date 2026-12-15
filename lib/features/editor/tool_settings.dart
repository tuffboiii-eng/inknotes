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
  text;

  /// Werkzeuge, die mit der Stift-Farbpalette arbeiten.
  bool get usesPenColors => this != highlighter && this != eraser;
}

/// Schriftgrößen der Textboxen (Punkte).
const kTextSizes = <double>[14, 20, 30];

/// Radierer: ganze Striche oder nur berührte Bereiche.
enum EraserMode { stroke, area }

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
    this.eraserMode = EraserMode.stroke,
    this.eraserSizes = const [6, 14, 30],
    this.eraserSizeIndex = 1,
    this.fingerDrawing = false,
    this.textSizeIndex = 1,
    this.textBold = false,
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
  final EraserMode eraserMode;
  final List<double> eraserSizes;
  final int eraserSizeIndex;

  /// Erlaubt Zeichnen mit dem Finger (sonst scrollt der Finger nur).
  final bool fingerDrawing;

  final int textSizeIndex;
  final bool textBold;
  double get textSize => kTextSizes[textSizeIndex.clamp(0, 2)];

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
    EraserMode? eraserMode,
    List<double>? eraserSizes,
    int? eraserSizeIndex,
    bool? fingerDrawing,
    int? textSizeIndex,
    bool? textBold,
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
    eraserMode: eraserMode ?? this.eraserMode,
    eraserSizes: eraserSizes ?? this.eraserSizes,
    eraserSizeIndex: eraserSizeIndex ?? this.eraserSizeIndex,
    fingerDrawing: fingerDrawing ?? this.fingerDrawing,
    textSizeIndex: textSizeIndex ?? this.textSizeIndex,
    textBold: textBold ?? this.textBold,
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
    'eraserMode': eraserMode.index,
    'eraserSizes': eraserSizes,
    'eraserSizeIndex': eraserSizeIndex,
    'fingerDrawing': fingerDrawing,
    'textSizeIndex': textSizeIndex,
    'textBold': textBold,
  };

  static ToolSettings fromJson(Map<String, dynamic> j) {
    const d = ToolSettings();
    List<int> ints(Object? v, List<int> def) => v is List && v.isNotEmpty
        ? v.map((e) => (e as num).toInt()).toList()
        : def;
    List<double> doubles(Object? v, List<double> def) =>
        v is List && v.length == 3
        ? v.map((e) => (e as num).toDouble()).toList()
        : def;
    int idx(Object? v, int def, int len) =>
        v is num ? v.toInt().clamp(0, len - 1) : def;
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
      eraserMode:
          EraserMode.values[idx(j['eraserMode'], 0, EraserMode.values.length)],
      eraserSizes: doubles(j['eraserSizes'], d.eraserSizes),
      eraserSizeIndex: idx(j['eraserSizeIndex'], 1, 3),
      fingerDrawing: j['fingerDrawing'] == true,
      textSizeIndex: idx(j['textSizeIndex'], 1, 3),
      textBold: j['textBold'] == true,
    );
  }
}

class ToolSettingsNotifier extends Notifier<ToolSettings> {
  static const _key = 'toolSettings';

  @override
  ToolSettings build() {
    final raw = ref.watch(sharedPrefsProvider).getString(_key);
    if (raw == null) return const ToolSettings();
    try {
      return ToolSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const ToolSettings();
    }
  }

  void update(ToolSettings Function(ToolSettings s) change) {
    state = change(state);
    ref.read(sharedPrefsProvider).setString(_key, jsonEncode(state.toJson()));
  }

  void selectTool(EditorTool t) => update((s) => s.copyWith(tool: t));

  void setPenType(PenType t) =>
      update((s) => s.copyWith(penType: t, tool: EditorTool.pen));

  /// Setzt die Farbe des aktuellen Favoriten-Platzes.
  void replaceColor(int color) => update((s) {
    if (s.tool == EditorTool.highlighter) {
      final c = [...s.highlighterColors];
      c[s.highlighterColorIndex.clamp(0, c.length - 1)] = color;
      return s.copyWith(highlighterColors: c);
    }
    final c = [...s.penColors];
    c[s.penColorIndex.clamp(0, c.length - 1)] = color;
    return s.copyWith(penColors: c);
  });

  /// Fügt einen Favoriten hinzu (max. 8) und wählt ihn aus.
  void addColor(int color) => update((s) {
    if (s.tool == EditorTool.highlighter) {
      final c = [...s.highlighterColors, color];
      if (c.length > 8) c.removeAt(0);
      return s.copyWith(
        highlighterColors: c,
        highlighterColorIndex: c.length - 1,
      );
    }
    final c = [...s.penColors, color];
    if (c.length > 8) c.removeAt(0);
    return s.copyWith(penColors: c, penColorIndex: c.length - 1);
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

  void selectColorIndex(int i) => update(
    (s) => s.tool == EditorTool.highlighter
        ? s.copyWith(highlighterColorIndex: i)
        : s.copyWith(penColorIndex: i),
  );

  void selectWidthIndex(int i) => update(
    (s) => switch (s.tool) {
      EditorTool.highlighter => s.copyWith(highlighterWidthIndex: i),
      EditorTool.eraser => s.copyWith(eraserSizeIndex: i),
      EditorTool.text => s.copyWith(textSizeIndex: i),
      EditorTool.pen ||
      EditorTool.shape ||
      EditorTool.lasso => s.copyWith(penWidthIndex: i),
    },
  );

  void setWidthValue(int i, double v) => update((s) {
    switch (s.tool) {
      case EditorTool.pen:
      case EditorTool.shape:
      case EditorTool.lasso:
        return s.copyWith(penWidths: [...s.penWidths]..[i] = v);
      case EditorTool.highlighter:
        return s.copyWith(highlighterWidths: [...s.highlighterWidths]..[i] = v);
      case EditorTool.eraser:
        return s.copyWith(eraserSizes: [...s.eraserSizes]..[i] = v);
      case EditorTool.text:
        return s;
    }
  });

  void setEraserMode(EraserMode m) =>
      update((s) => s.copyWith(eraserMode: m, tool: EditorTool.eraser));

  void setFingerDrawing(bool v) => update((s) => s.copyWith(fingerDrawing: v));

  void setTextBold(bool v) => update((s) => s.copyWith(textBold: v));
}

final toolSettingsProvider =
    NotifierProvider<ToolSettingsNotifier, ToolSettings>(
      ToolSettingsNotifier.new,
    );
