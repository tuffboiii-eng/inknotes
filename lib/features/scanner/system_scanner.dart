import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Apples eingebauter Dokumentenscanner (VisionKit) – nur in der iPad-App.
/// Liefert die bestmögliche Bildqualität: volle Kameraauflösung, Apples
/// Kantenerkennung und Bildaufbereitung, komplett auf dem Gerät.
class SystemScanner {
  static const _channel = MethodChannel('inknotes/docscan');

  static bool get _ios =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  /// Gibt es den Scanner auf diesem Gerät?
  static Future<bool> available() async {
    if (!_ios) return false;
    try {
      return await _channel.invokeMethod<bool>('isAvailable') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Öffnet den Scanner. Liefert eine JPEG-Datei pro Seite (schon entzerrt),
  /// null bei Abbruch. Wirft bei Fehlern.
  static Future<List<Uint8List>?> scan() async {
    final pages = await _channel.invokeListMethod<Object?>('scan');
    if (pages == null) return null;
    return [
      for (final p in pages)
        if (p is Uint8List) p,
    ];
  }
}
