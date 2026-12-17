import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Im Browser schreibt der Rekorder in einen Blob; der Pfad ist egal.
Future<String> newRecordingPath(String ext) async => '';

/// Holt die Bytes aus der Blob-URL des Rekorders.
Future<Uint8List?> takeRecording(String url) async {
  try {
    final res = await web.window.fetch(url.toJS).toDart;
    final buf = await res.arrayBuffer().toDart;
    web.URL.revokeObjectURL(url);
    return buf.toDart.asUint8List();
  } catch (_) {
    return null;
  }
}
