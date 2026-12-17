import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../cv/raster.dart';
import 'camera_impl_stub.dart'
    if (dart.library.js_interop) 'camera_impl_web.dart'
    if (dart.library.io) 'camera_impl_io.dart';

/// Warum die Kamera nicht startet.
enum CameraIssue {
  /// Browser/Gerät kann keine Kamera öffnen (oder Seite nicht über HTTPS).
  unsupported,

  /// Zugriff verweigert.
  denied,

  /// Keine Kamera gefunden.
  notFound,

  /// Kamera wird von einer anderen App/einem anderen Tab benutzt.
  inUse,

  unknown,
}

class ScanCameraException implements Exception {
  const ScanCameraException(this.issue, [this.detail]);
  final CameraIssue issue;
  final String? detail;

  @override
  String toString() => 'ScanCameraException($issue, $detail)';
}

/// Kamera für den Dokumentenscanner: Live-Bild, kleine Bilder für die
/// Erkennung und Aufnahmen in voller Auflösung.
abstract class ScanCamera {
  factory ScanCamera() => createScanCamera();

  /// Startet die (Rück-)Kamera. Wirft [ScanCameraException].
  Future<void> start({bool front = false});

  /// Gibt die Kamera vollständig frei.
  Future<void> stop();

  bool get running;
  bool get front;

  /// Pixelgröße des Live-Bildes (wie angezeigt ausgerichtet).
  Size? get frameSize;

  /// Live-Bild, füllt den verfügbaren Platz (ganzes Bild sichtbar).
  Widget buildPreview();

  /// Aktuelles Bild, verkleinert auf höchstens [maxSide].
  Future<RgbaImage?> grabFrame(int maxSide);

  /// Aufnahme in hoher Auflösung als kodiertes Bild (JPEG).
  Future<Uint8List?> capture();

  bool get torchAvailable;
  bool get torchOn;
  Future<void> setTorch(bool on);

  Future<bool> hasMultipleCameras();
}
