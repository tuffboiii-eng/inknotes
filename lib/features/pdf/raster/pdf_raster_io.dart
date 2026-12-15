import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:printing/printing.dart';

/// Seitengrößen in Punkt (über eine sehr grobe Rasterung).
Future<List<ui.Size>> pdfPageSizes(Uint8List bytes) async {
  const dpi = 36.0;
  final sizes = <ui.Size>[];
  await for (final r in Printing.raster(bytes, dpi: dpi)) {
    sizes.add(ui.Size(r.width * 72 / dpi, r.height * 72 / dpi));
  }
  return sizes;
}

/// Rastert eine Seite mit [scale] × 72 dpi.
Future<ui.Image?> rasterPdfPage(
  String docKey,
  Uint8List bytes,
  int pageIndex,
  double scale,
) async {
  await for (final r in Printing.raster(
    bytes,
    pages: [pageIndex],
    dpi: 72 * scale,
  )) {
    return r.toImage();
  }
  return null;
}
