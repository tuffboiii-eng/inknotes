import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:web/web.dart' as web;

JSObject? _lib;
final Map<String, Future<JSObject>> _docs = {};

String get _base {
  final v = globalContext['dartPdfJsBaseUrl'];
  return v.isA<JSString>() ? (v as JSString).toDart : 'pdfjs/';
}

Future<JSObject> _pdfjs() async {
  final cached = _lib;
  if (cached != null) return cached;
  final mod = await importModule('${_base}pdf.min.mjs'.toJS).toDart;
  (mod['GlobalWorkerOptions'] as JSObject)['workerSrc'] =
      '${_base}pdf.worker.min.mjs'.toJS;
  return _lib = mod;
}

Future<JSObject> _open(Uint8List bytes) async {
  final lib = await _pdfjs();
  final params = JSObject()
    // Kopie: pdf.js übernimmt den Puffer
    ..['data'] = Uint8List.fromList(bytes).toJS
    ..['cMapUrl'] = '${_base}cmaps/'.toJS
    ..['cMapPacked'] = true.toJS
    ..['standardFontDataUrl'] = '${_base}standard_fonts/'.toJS;
  final task = lib.callMethod<JSObject>('getDocument'.toJS, params);
  final doc = await (task['promise'] as JSPromise<JSObject>).toDart;
  _tasks[doc] = task;
  return doc;
}

final _tasks = Expando<JSObject>();

/// Ruft eine Methode nur auf, wenn es sie gibt (pdf.js ändert seine API).
void _maybeCall(JSObject? o, String method) {
  if (o != null && o.has(method)) o.callMethod(method.toJS);
}

Future<JSObject> _page(JSObject doc, int index) => doc
    .callMethod<JSPromise<JSObject>>('getPage'.toJS, (index + 1).toJS)
    .toDart;

JSObject _viewport(JSObject page, double scale) => page.callMethod<JSObject>(
  'getViewport'.toJS,
  JSObject()..['scale'] = scale.toJS,
);

double _num(JSObject o, String key) => (o[key] as JSNumber).toDartDouble;

/// Seitengrößen in Punkt – exakt aus dem PDF.
Future<List<ui.Size>> pdfPageSizes(Uint8List bytes) async {
  final doc = await _open(bytes);
  try {
    final n = (doc['numPages'] as JSNumber).toDartInt;
    final sizes = <ui.Size>[];
    for (var i = 0; i < n; i++) {
      final page = await _page(doc, i);
      final vp = _viewport(page, 1);
      sizes.add(ui.Size(_num(vp, 'width'), _num(vp, 'height')));
      _maybeCall(page, 'cleanup');
    }
    return sizes;
  } finally {
    _maybeCall(_tasks[doc], 'destroy');
  }
}

/// Rastert eine Seite mit [scale] × 72 dpi.
Future<ui.Image?> rasterPdfPage(
  String docKey,
  Uint8List bytes,
  int pageIndex,
  double scale,
) async {
  final doc = await (_docs[docKey] ??= _open(bytes));
  final page = await _page(doc, pageIndex);
  final base = _viewport(page, 1);
  // Höchstens ~4096 px Kantenlänge (Speicher auf dem iPad schonen)
  final maxSide = math.max(_num(base, 'width'), _num(base, 'height'));
  final s = math.min(scale, 4096 / maxSide);
  final vp = _viewport(page, s);
  final w = _num(vp, 'width').ceil();
  final h = _num(vp, 'height').ceil();

  final canvas = web.document.createElement('canvas') as web.HTMLCanvasElement
    ..width = w
    ..height = h;
  final ctx = canvas.getContext('2d') as web.CanvasRenderingContext2D;
  ctx.fillStyle = 'white'.toJS;
  ctx.fillRect(0, 0, w, h);
  final task = page.callMethod<JSObject>(
    'render'.toJS,
    JSObject()
      ..['canvasContext'] = ctx
      ..['viewport'] = vp,
  );
  await (task['promise'] as JSPromise).toDart;
  final data = ctx.getImageData(0, 0, w, h).data.toDart;
  _maybeCall(page, 'cleanup');
  final pixels = Uint8List.view(
    data.buffer,
    data.offsetInBytes,
    data.lengthInBytes,
  );

  final done = Completer<ui.Image>();
  ui.decodeImageFromPixels(
    pixels,
    w,
    h,
    ui.PixelFormat.rgba8888,
    done.complete,
  );
  return done.future;
}
