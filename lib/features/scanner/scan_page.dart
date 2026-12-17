import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import 'codec/image_codec.dart';
import 'cv/enhance.dart';
import 'cv/pipeline.dart';
import 'cv/quad.dart';
import 'cv/raster.dart';

/// Größe der Vorschaubilder im Scanner.
const _previewSide = 1400;

/// Eine gescannte Seite: Originalaufnahme, Ecken, Drehung, Verbesserung
/// und das fertige Ergebnis (JPEG).
class ScanPage {
  ScanPage({
    required this.source,
    required this.sourceSize,
    required this.quad,
    required this.autoQuad,
    required this.detected,
    required this.filter,
    this.paper = 0xFFFFFFFF,
  });

  /// Blattfarbe für „Nur Schrift“.
  final int paper;

  static int _ids = 0;
  final int id = _ids++;

  /// Originalaufnahme (kodiert).
  final Uint8List source;

  /// Größe der dekodierten Aufnahme (Koordinatensystem von [quad]).
  final ui.Size sourceSize;

  Quad quad;

  /// Automatisch erkannte Ecken (zum Zurücksetzen).
  final Quad autoQuad;
  final bool detected;
  int turns = 0;
  ScanFilter filter;

  Uint8List? jpeg;
  ui.Size? resultSize;
  ui.Image? preview;
  ui.Image? sourcePreview;
  bool busy = false;

  /// Erstellt eine Seite aus einer Aufnahme. [liveQuad] (0…1) stammt aus der
  /// Live-Erkennung, [liveAspect] ist das Seitenverhältnis des Live-Bildes.
  static Future<ScanPage> fromCapture(
    Uint8List bytes, {
    Quad? liveQuad,
    double? liveAspect,
    required ScanFilter filter,
    int paper = 0xFFFFFFFF,
  }) async {
    final src = await decodeImage(bytes, maxSide: kMaxCaptureSide);
    // Nur übernehmen, wenn Aufnahme und Live-Bild denselben Ausschnitt zeigen.
    final aspect = src.width / src.height;
    final live =
        liveQuad != null &&
            liveAspect != null &&
            (aspect / liveAspect - 1).abs() < 0.02
        ? liveQuad
        : null;
    final (quad, detected) = await compute(_locate, (src, live));
    final page = ScanPage(
      source: bytes,
      sourceSize: ui.Size(src.width.toDouble(), src.height.toDouble()),
      quad: quad,
      autoQuad: quad,
      detected: detected,
      filter: filter,
      paper: paper,
    );
    await page.process(decoded: src);
    return page;
  }

  /// Seite aus Apples Dokumentenscanner: schon entzerrt und zugeschnitten,
  /// die Ecken sind daher das ganze Bild.
  static Future<ScanPage> fromScanned(
    Uint8List bytes, {
    required ScanFilter filter,
    int paper = 0xFFFFFFFF,
  }) async {
    final src = await decodeImage(bytes, maxSide: kMaxScannedSide);
    final w = src.width.toDouble(), h = src.height.toDouble();
    final quad = Quad.fromRect(0, 0, w, h);
    final page = ScanPage(
      source: bytes,
      sourceSize: ui.Size(w, h),
      quad: quad,
      autoQuad: quad,
      detected: true,
      filter: filter,
      paper: paper,
    );
    page.maxDecodeSide = kMaxScannedSide;
    await page.process(decoded: src);
    return page;
  }

  /// Größte Seitenlänge beim Dekodieren der Aufnahme.
  int maxDecodeSide = kMaxCaptureSide;

  /// Berechnet das Ergebnis neu (nach Drehen, Zuschneiden, Filterwechsel).
  Future<void> process({RgbaImage? decoded}) async {
    busy = true;
    try {
      final src = decoded ?? await decodeImage(source, maxSide: maxDecodeSide);
      final result = await compute(_render, (src, quad, turns, filter, paper));
      jpeg = await encodeJpeg(
        result,
        quality: filter == ScanFilter.blackWhite || filter == ScanFilter.inkOnly
            ? 92
            : 88,
      );
      resultSize = ui.Size(result.width.toDouble(), result.height.toDouble());
      final old = preview;
      preview = await toUiImage(downscaleRgba(result, _previewSide));
      old?.dispose();
    } finally {
      busy = false;
    }
  }

  /// Originalaufnahme zum Anzeigen (Ecken anpassen, Vergleich).
  Future<ui.Image> loadSourcePreview() async {
    final existing = sourcePreview;
    if (existing != null) return existing;
    final img = await decodeImage(source, maxSide: _previewSide);
    final ui.Image image = await toUiImage(img);
    sourcePreview = image;
    return image;
  }

  void dispose() {
    preview?.dispose();
    sourcePreview?.dispose();
    preview = null;
    sourcePreview = null;
  }
}

(Quad, bool) _locate((RgbaImage, Quad?) a) =>
    locateDocument(a.$1, liveNormalized: a.$2);

RgbaImage _render((RgbaImage, Quad, int, ScanFilter, int) a) =>
    renderScan(a.$1, a.$2, quarterTurns: a.$3, filter: a.$4, paper: a.$5);
