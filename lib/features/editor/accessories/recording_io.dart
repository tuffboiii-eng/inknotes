import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

/// Pfad für eine neue Aufnahme (iPad: temporäre Datei).
Future<String> newRecordingPath(String ext) async {
  final dir = await getTemporaryDirectory();
  return '${dir.path}/inknotes_rec_${DateTime.now().millisecondsSinceEpoch}.$ext';
}

/// Liest die fertige Aufnahme und räumt die temporäre Datei auf.
Future<Uint8List?> takeRecording(String path) async {
  final f = File(path);
  if (!await f.exists()) return null;
  final bytes = await f.readAsBytes();
  try {
    await f.delete();
  } catch (_) {}
  return bytes;
}
