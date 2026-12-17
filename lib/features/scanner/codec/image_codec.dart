import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../cv/raster.dart';
import 'jpeg_stub.dart'
    if (dart.library.js_interop) 'jpeg_web.dart'
    if (dart.library.io) 'jpeg_io.dart'
    as jpeg;

/// Dekodiert ein Bild (JPEG, PNG, HEIC je nach Plattform) zu RGBA und
/// verkleinert es auf höchstens [maxSide].
Future<RgbaImage> decodeImage(Uint8List bytes, {int maxSide = 1 << 30}) async {
  final codec = await ui.instantiateImageCodec(bytes);
  final frame = await codec.getNextFrame();
  final img = frame.image;
  try {
    final data = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (data == null) throw StateError('decode failed');
    final rgba = RgbaImage(
      img.width,
      img.height,
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
    return downscaleRgba(rgba, maxSide);
  } finally {
    img.dispose();
    codec.dispose();
  }
}

/// Erzeugt ein anzeigbares Bild.
Future<ui.Image> toUiImage(RgbaImage img) {
  final c = Completer<ui.Image>();
  ui.decodeImageFromPixels(
    img.data,
    img.width,
    img.height,
    ui.PixelFormat.rgba8888,
    c.complete,
  );
  return c.future;
}

/// JPEG-Kodierung (Browser: Canvas, App: im Hintergrund-Isolate).
Future<Uint8List> encodeJpeg(RgbaImage img, {int quality = 90}) =>
    jpeg.encodeJpeg(img, quality);
