import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;

import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

import '../cv/raster.dart';
import 'scan_camera.dart';

ScanCamera createScanCamera() => _WebScanCamera();

/// Kamera im Browser über `getUserMedia` und ein `<video>`-Element.
class _WebScanCamera implements ScanCamera {
  _WebScanCamera() {
    _video
      ..autoplay = true
      ..muted = true
      ..playsInline = true
      ..setAttribute('playsinline', '')
      ..setAttribute('muted', '');
    _video.style
      ..width = '100%'
      ..height = '100%'
      ..objectFit = 'contain'
      ..backgroundColor = 'black'
      ..pointerEvents = 'none';
    ui_web.platformViewRegistry.registerViewFactory(
      _viewType,
      (int _) => _video,
    );
  }

  static int _seq = 0;
  final String _viewType = 'inknotes-scan-video-${_seq++}';
  final web.HTMLVideoElement _video = web.HTMLVideoElement();
  final web.HTMLCanvasElement _canvas = web.HTMLCanvasElement();
  web.MediaStream? _stream;
  bool _front = false;
  bool _torch = false;
  bool _torchAvailable = false;

  @override
  bool get running => _stream != null;

  @override
  bool get front => _front;

  @override
  Size? get frameSize {
    final w = _video.videoWidth, h = _video.videoHeight;
    return w > 0 && h > 0 ? Size(w.toDouble(), h.toDouble()) : null;
  }

  @override
  Widget buildPreview() => HtmlElementView(viewType: _viewType);

  web.MediaDevices? get _devices {
    final nav = web.window.navigator as JSObject;
    if (!nav.has('mediaDevices')) return null;
    return web.window.navigator.mediaDevices;
  }

  @override
  Future<void> start({bool front = false}) async {
    await stop();
    _front = front;
    final devices = _devices;
    if (devices == null || !web.window.isSecureContext) {
      throw const ScanCameraException(CameraIssue.unsupported);
    }
    final constraints =
        {
              'audio': false,
              'video': {
                'facingMode': {'ideal': front ? 'user' : 'environment'},
                'width': {'ideal': 3840},
                'height': {'ideal': 2160},
              },
            }.jsify()!
            as web.MediaStreamConstraints;
    web.MediaStream stream;
    try {
      stream = await devices.getUserMedia(constraints).toDart;
    } catch (e) {
      throw ScanCameraException(_issueOf(e), e.toString());
    }
    _stream = stream;
    _video.srcObject = stream;
    try {
      await _video.play().toDart;
    } catch (_) {
      // Autoplay-Sperre: das Bild startet beim nächsten Tippen.
    }
    // Warten, bis das erste Bild da ist.
    for (var i = 0; i < 100 && _video.videoWidth == 0; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 30));
    }
    _torch = false;
    _torchAvailable = false;
    final track = _track;
    if (track != null && (track as JSObject).has('getCapabilities')) {
      try {
        final caps = track.getCapabilities() as JSObject;
        _torchAvailable = caps.has('torch') && caps['torch'] != null;
      } catch (_) {}
    }
  }

  web.MediaStreamTrack? get _track {
    final s = _stream;
    if (s == null) return null;
    final tracks = s.getVideoTracks().toDart;
    return tracks.isEmpty ? null : tracks.first;
  }

  static CameraIssue _issueOf(Object e) {
    String? name;
    try {
      name = ((e as JSObject)['name'] as JSString?)?.toDart;
    } catch (_) {}
    final text = '${name ?? ''} $e';
    if (text.contains('NotAllowed') || text.contains('Security')) {
      return CameraIssue.denied;
    }
    if (text.contains('NotFound') || text.contains('Overconstrained')) {
      return CameraIssue.notFound;
    }
    if (text.contains('NotReadable') || text.contains('Abort')) {
      return CameraIssue.inUse;
    }
    if (text.contains('NotSupported') || text.contains('TypeError')) {
      return CameraIssue.unsupported;
    }
    return CameraIssue.unknown;
  }

  @override
  Future<void> stop() async {
    final s = _stream;
    _stream = null;
    if (s != null) {
      for (final t in s.getTracks().toDart) {
        t.stop();
      }
    }
    _video.srcObject = null;
    _torch = false;
  }

  web.CanvasRenderingContext2D _context(int w, int h) {
    if (_canvas.width != w) _canvas.width = w;
    if (_canvas.height != h) _canvas.height = h;
    return _canvas.getContext('2d', {'willReadFrequently': true}.jsify())!
        as web.CanvasRenderingContext2D;
  }

  @override
  Future<RgbaImage?> grabFrame(int maxSide) async {
    final vw = _video.videoWidth, vh = _video.videoHeight;
    if (!running || vw == 0 || vh == 0) return null;
    final s = maxSide / (vw > vh ? vw : vh);
    final scale = s < 1 ? s : 1.0;
    final w = (vw * scale).round(), h = (vh * scale).round();
    final ctx = _context(w, h);
    ctx.drawImage(_video, 0, 0, w, h);
    final data = ctx.getImageData(0, 0, w, h).data.toDart;
    return RgbaImage(
      w,
      h,
      Uint8List.view(data.buffer, data.offsetInBytes, data.lengthInBytes),
    );
  }

  @override
  Future<Uint8List?> capture() async {
    final vw = _video.videoWidth, vh = _video.videoHeight;
    if (!running || vw == 0 || vh == 0) return null;
    final ctx = _context(vw, vh);
    ctx.drawImage(_video, 0, 0, vw, vh);
    final completer = Completer<web.Blob?>();
    _canvas.toBlob(
      ((web.Blob? b) => completer.complete(b)).toJS,
      'image/jpeg',
      0.93.toJS,
    );
    final blob = await completer.future;
    if (blob == null) return null;
    final buf = await blob.arrayBuffer().toDart;
    return buf.toDart.asUint8List();
  }

  @override
  bool get torchAvailable => _torchAvailable;

  @override
  bool get torchOn => _torch;

  @override
  Future<void> setTorch(bool on) async {
    final track = _track;
    if (track == null || !_torchAvailable) return;
    try {
      await track
          .applyConstraints(
            {
                  'advanced': [
                    {'torch': on},
                  ],
                }.jsify()!
                as web.MediaTrackConstraints,
          )
          .toDart;
      _torch = on;
    } catch (_) {
      _torchAvailable = false;
    }
  }

  @override
  Future<bool> hasMultipleCameras() async {
    final devices = _devices;
    if (devices == null) return false;
    try {
      final list = (await devices.enumerateDevices().toDart).toDart;
      return list.where((d) => d.kind == 'videoinput').length > 1;
    } catch (_) {
      return false;
    }
  }
}
