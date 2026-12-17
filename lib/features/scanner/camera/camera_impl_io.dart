import 'dart:math' as math;
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';

import '../cv/raster.dart';
import 'scan_camera.dart';

ScanCamera createScanCamera() => _IoScanCamera();

/// Kamera in der iPad-App über das Kamera-Plugin (AVFoundation).
class _IoScanCamera implements ScanCamera {
  CameraController? _c;
  CameraImage? _latest;
  bool _front = false;
  bool _torch = false;
  List<CameraDescription>? _cams;

  @override
  bool get running => _c?.value.isInitialized ?? false;

  @override
  bool get front => _front;

  @override
  Size? get frameSize {
    final f = _latest;
    if (f == null) return null;
    return Size(f.width.toDouble(), f.height.toDouble());
  }

  @override
  Widget buildPreview() {
    final c = _c;
    final size = frameSize;
    if (c == null || !running || size == null) {
      return const ColoredBox(color: Colors.black);
    }
    // Das Vorschaubild stammt aus denselben Puffern wie die Einzelbilder –
    // gleiches Seitenverhältnis, ganz sichtbar.
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: AspectRatio(
          aspectRatio: size.width / size.height,
          child: c.buildPreview(),
        ),
      ),
    );
  }

  @override
  Future<void> start({bool front = false}) async {
    await stop();
    _front = front;
    try {
      _cams ??= await availableCameras();
    } on CameraException catch (e) {
      throw ScanCameraException(_issueOf(e), e.description);
    }
    final cams = _cams!;
    if (cams.isEmpty) throw const ScanCameraException(CameraIssue.notFound);
    final want = front ? CameraLensDirection.front : CameraLensDirection.back;
    final desc = cams.firstWhere(
      (c) => c.lensDirection == want,
      orElse: () => cams.first,
    );
    final c = CameraController(
      desc,
      ResolutionPreset.max,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.bgra8888,
    );
    try {
      await c.initialize();
      await c.startImageStream((img) => _latest = img);
    } on CameraException catch (e) {
      await c.dispose();
      throw ScanCameraException(_issueOf(e), e.description);
    }
    _c = c;
    for (var i = 0; i < 100 && _latest == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 30));
    }
  }

  static CameraIssue _issueOf(CameraException e) {
    final code = e.code.toLowerCase();
    if (code.contains('denied') || code.contains('restricted')) {
      return CameraIssue.denied;
    }
    if (code.contains('notfound') || code.contains('nocamera')) {
      return CameraIssue.notFound;
    }
    return CameraIssue.unknown;
  }

  @override
  Future<void> stop() async {
    final c = _c;
    _c = null;
    _latest = null;
    _torch = false;
    if (c == null) return;
    try {
      if (c.value.isStreamingImages) await c.stopImageStream();
    } catch (_) {}
    await c.dispose();
  }

  @override
  Future<RgbaImage?> grabFrame(int maxSide) async {
    final f = _latest;
    if (f == null || f.planes.isEmpty) return null;
    return _convert(f, maxSide);
  }

  /// BGRA-Einzelbild → verkleinertes RGBA.
  static RgbaImage _convert(CameraImage f, int maxSide) {
    final plane = f.planes.first;
    final src = plane.bytes;
    final stride = plane.bytesPerRow;
    final s = math.min(1.0, maxSide / math.max(f.width, f.height));
    final w = math.max(1, (f.width * s).round());
    final h = math.max(1, (f.height * s).round());
    final out = Uint8List(w * h * 4);
    for (var y = 0; y < h; y++) {
      final sy = math.min(f.height - 1, (y / s).floor());
      for (var x = 0; x < w; x++) {
        final sx = math.min(f.width - 1, (x / s).floor());
        final i = sy * stride + sx * 4;
        final o = (y * w + x) * 4;
        out[o] = src[i + 2];
        out[o + 1] = src[i + 1];
        out[o + 2] = src[i];
        out[o + 3] = 255;
      }
    }
    return RgbaImage(w, h, out);
  }

  @override
  Future<Uint8List?> capture() async {
    final c = _c;
    if (c == null || !running) return null;
    try {
      final file = await c.takePicture();
      return await file.readAsBytes();
    } catch (_) {
      return null;
    }
  }

  @override
  bool get torchAvailable => running && !_front;

  @override
  bool get torchOn => _torch;

  @override
  Future<void> setTorch(bool on) async {
    final c = _c;
    if (c == null) return;
    try {
      await c.setFlashMode(on ? FlashMode.torch : FlashMode.off);
      _torch = on;
    } catch (_) {}
  }

  @override
  Future<bool> hasMultipleCameras() async {
    try {
      _cams ??= await availableCameras();
      return _cams!.length > 1;
    } catch (_) {
      return false;
    }
  }
}
