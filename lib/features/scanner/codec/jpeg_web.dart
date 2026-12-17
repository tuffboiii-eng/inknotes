import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import '../cv/raster.dart';

Future<Uint8List> encodeJpeg(RgbaImage img, int quality) async {
  final canvas = web.HTMLCanvasElement()
    ..width = img.width
    ..height = img.height;
  final ctx = canvas.getContext('2d')! as web.CanvasRenderingContext2D;
  final clamped = Uint8ClampedList.view(
    img.data.buffer,
    img.data.offsetInBytes,
    img.width * img.height * 4,
  );
  ctx.putImageData(
    web.ImageData(clamped.toJS, img.width, img.height.toJS),
    0,
    0,
  );
  final c = Completer<web.Blob?>();
  canvas.toBlob(
    ((web.Blob? b) => c.complete(b)).toJS,
    'image/jpeg',
    (quality / 100).toJS,
  );
  final blob = await c.future;
  if (blob == null) throw StateError('JPEG encode failed');
  final buf = await blob.arrayBuffer().toDart;
  // Canvas freigeben (iOS begrenzt den Canvas-Speicher).
  canvas
    ..width = 0
    ..height = 0;
  return buf.toDart.asUint8List();
}
