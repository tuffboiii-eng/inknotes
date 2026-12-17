import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/appearance.dart';
import '../../../core/haptics.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../pdf/pdf_service.dart' show pickImage;
import '../camera/scan_camera.dart';
import '../codec/image_codec.dart';
import '../cv/detector.dart';
import '../cv/pipeline.dart' show kMaxCaptureSide;
import '../cv/quad.dart';
import '../scan_page.dart';
import '../scan_settings.dart';
import '../system_scanner.dart';
import 'corner_editor.dart';
import 'scan_review.dart';
import 'scan_style.dart';

/// Fertig gescannte Seite für das Notizbuch.
class ScanOutput {
  const ScanOutput(this.jpeg, this.size);
  final Uint8List jpeg;
  final Size size;
}

/// Öffnet den Dokumentenscanner. Liefert die Seiten in Reihenfolge, oder
/// null, wenn abgebrochen wurde.
Future<List<ScanOutput>?> showScanner(BuildContext context) {
  return Navigator.of(context, rootNavigator: true).push<List<ScanOutput>>(
    PageRouteBuilder(
      opaque: true,
      transitionDuration: const Duration(milliseconds: 280),
      reverseTransitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (_, _, _) => const ScannerScreen(),
      transitionsBuilder: (_, anim, _, child) => FadeTransition(
        opacity: anim,
        child: ScaleTransition(
          scale: Tween(
            begin: 0.97,
            end: 1.0,
          ).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
          child: child,
        ),
      ),
    ),
  );
}

enum _Mode { waiting, camera, review, corners }

enum _Hint {
  starting,
  next,
  point,
  hold,
  closer,
  dark,
  blurry,
  ready,
  capturing,
  processing,
}

class ScannerScreen extends ConsumerStatefulWidget {
  const ScannerScreen({super.key});

  @override
  ConsumerState<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends ConsumerState<ScannerScreen>
    with TickerProviderStateMixin {
  ScanCamera? _camera;
  CameraIssue? _error;
  bool _starting = false;
  bool _multiCam = false;
  _Mode _mode = _Mode.waiting;

  /// Apples Dokumentenscanner statt der eigenen Kamera (iPad-App).
  bool _system = false;
  final List<ScanPage> _pages = [];
  int _reviewIndex = 0;
  int? _retakeIndex;
  int? _cropIndex;

  // Live-Erkennung
  bool _loopRunning = false;
  Quad? _target; // normiert 0…1
  Quad? _shown; // normiert, geglättet für die Anzeige
  double _opacity = 0;
  double _ready = 0; // angezeigte Bereitschaft (geglättet)
  bool _isReady = false;
  double _hold = 0; // 0…1 Fortschritt bis zur Auto-Aufnahme
  final List<Quad> _recent = [];
  int _missing = 99;
  double _maxSharp = 0;
  bool _armed = true;
  Quad? _lastCaptureQuad;
  DateTime _lastCaptureAt = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastDetectAt = DateTime.now();
  _Hint _hint = _Hint.starting;

  // Aufnahme
  bool _capturing = false;
  ui.Image? _frozen;
  late final AnimationController _flash = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  late final AnimationController _thumbPop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
  );

  // Anzeige-Takt für weiche Rahmenbewegung
  late final Ticker _ticker = createTicker(_onTick);
  final _overlayTick = ValueNotifier<int>(0);
  Duration _lastTick = Duration.zero;
  double _pulse = 0;

  AppLifecycleListener? _life;

  @override
  void initState() {
    super.initState();
    _ticker.start();
    _life = AppLifecycleListener(
      onHide: () {
        if (_mode == _Mode.camera) _camera?.stop();
      },
      onShow: () {
        if (_mode == _Mode.camera && mounted) _startCamera();
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _begin());
  }

  @override
  void dispose() {
    _life?.dispose();
    _ticker.dispose();
    _flash.dispose();
    _thumbPop.dispose();
    _overlayTick.dispose();
    _camera?.stop();
    _frozen?.dispose();
    for (final p in _pages) {
      p.dispose();
    }
    super.dispose();
  }

  // ------------------------------------------------------------ Start

  /// In der iPad-App Apples Scanner (beste Qualität), sonst die eigene
  /// Kamera mit Live-Erkennung.
  Future<void> _begin() async {
    final settings = ref.read(scanSettingsProvider);
    if (settings.systemScanner && await SystemScanner.available()) {
      if (!mounted) return;
      _system = true;
      await _systemScan();
      return;
    }
    if (!mounted) return;
    setState(() => _mode = _Mode.camera);
    await _startCamera();
  }

  /// Öffnet Apples Scanner und übernimmt die Seiten in die Prüfansicht.
  Future<void> _systemScan({int? retake}) async {
    final l = AppLocalizations.of(context);
    setState(() => _mode = _Mode.waiting);
    List<Uint8List>? shots;
    var failed = false;
    try {
      shots = await SystemScanner.scan();
    } catch (e) {
      debugPrint('System scanner failed: $e');
      failed = true;
    }
    if (!mounted) return;
    final settings = ref.read(scanSettingsProvider);
    final paper = ref.read(appearanceProvider).paper;
    final added = <ScanPage>[];
    for (final bytes in shots ?? const <Uint8List>[]) {
      try {
        added.add(
          await ScanPage.fromScanned(
            bytes,
            filter: settings.filter,
            paper: paper,
          ),
        );
      } catch (e) {
        debugPrint('Scanned page failed: $e');
        failed = true;
      }
    }
    if (!mounted) {
      for (final p in added) {
        p.dispose();
      }
      return;
    }
    if (added.isEmpty) {
      if (failed) _showMessage(l.scanCaptureFailed);
      if (_pages.isNotEmpty) {
        setState(() => _mode = _Mode.review);
      } else if (failed) {
        // Notfalls die eigene Kamera.
        _system = false;
        setState(() => _mode = _Mode.camera);
        await _startCamera();
      } else {
        Navigator.of(context).pop();
      }
      return;
    }
    int index;
    if (retake != null && retake < _pages.length) {
      _pages[retake].dispose();
      _pages[retake] = added.first;
      for (final p in added.skip(1)) {
        p.dispose();
      }
      index = retake;
    } else {
      index = _pages.length;
      _pages.addAll(added);
    }
    setState(() {
      _mode = _Mode.review;
      _reviewIndex = index;
    });
  }

  Widget _waitingView(AppLocalizations l) => ColoredBox(
    key: const ValueKey('waiting'),
    color: ScanColors.background,
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CupertinoActivityIndicator(radius: 14, color: Colors.white),
          const SizedBox(height: 14),
          Text(
            _system ? l.scanProcessing : l.scanStarting,
            style: const TextStyle(color: Colors.white70, fontSize: 15),
          ),
        ],
      ),
    ),
  );

  // ------------------------------------------------------------ Kamera

  Future<void> _startCamera({bool? front}) async {
    if (_starting) return;
    _starting = true;
    setState(() {
      _error = null;
      _hint = _Hint.starting;
    });
    try {
      _camera ??= ScanCamera();
      await _camera!.start(front: front ?? _camera!.front);
      _multiCam = await _camera!.hasMultipleCameras();
      _resetTracking();
      if (mounted) setState(() => _hint = _Hint.point);
      unawaited(_detectLoop());
    } on ScanCameraException catch (e) {
      if (mounted) setState(() => _error = e.issue);
    } catch (_) {
      if (mounted) setState(() => _error = CameraIssue.unsupported);
    } finally {
      _starting = false;
    }
  }

  Future<void> _stopCamera() async {
    await _camera?.stop();
  }

  void _resetTracking() {
    _target = null;
    _recent.clear();
    _missing = 99;
    _hold = 0;
    _isReady = false;
    _maxSharp = 0;
  }

  Future<void> _detectLoop() async {
    if (_loopRunning) return;
    _loopRunning = true;
    try {
      while (mounted && _mode == _Mode.camera && (_camera?.running ?? false)) {
        final sw = Stopwatch()..start();
        if (!_capturing) {
          final frame = await _camera!.grabFrame(kDetectionSide);
          if (frame != null && mounted && !_capturing) {
            _onDetection(detectDocument(frame));
          }
        }
        // Höchstens etwa die Hälfte der Zeit rechnen: Vorschau bleibt flüssig.
        final wait = math.max(70, sw.elapsedMilliseconds * 2);
        await Future<void>.delayed(Duration(milliseconds: wait));
      }
    } finally {
      _loopRunning = false;
    }
  }

  void _onDetection(Detection? det) {
    final now = DateTime.now();
    final dt = now.difference(_lastDetectAt).inMilliseconds / 1000;
    _lastDetectAt = now;
    final settings = ref.read(scanSettingsProvider);
    final sinceCapture = now.difference(_lastCaptureAt);
    _Hint hint;
    if (det == null || det.score < 0.3) {
      _missing++;
      _recent.clear();
      _hold = 0;
      _isReady = false;
      if (_missing >= 4) _target = null;
      if (_missing >= 3 && sinceCapture > const Duration(milliseconds: 700)) {
        _armed = true;
      }
      hint = _Hint.point;
    } else {
      final q = det.normalized;
      _missing = 0;
      if (_target != null && q.maxCornerDistance(_target!) > 0.2) {
        _recent.clear();
      }
      _target = _target == null ? q : Quad.lerp(_target!, q, 0.6);
      _recent.add(q);
      if (_recent.length > 7) _recent.removeAt(0);
      _maxSharp = math.max(_maxSharp * 0.96, det.sharpness);
      if (!_armed &&
          (_lastCaptureQuad == null ||
              q.maxCornerDistance(_lastCaptureQuad!) > 0.12) &&
          sinceCapture > const Duration(milliseconds: 900)) {
        _armed = true;
      }
      var stable = _recent.length >= 5;
      for (var i = 1; i < _recent.length && stable; i++) {
        if (_recent[i].maxCornerDistance(_recent[i - 1]) > 0.012) {
          stable = false;
        }
      }
      final dark = det.brightness < 55;
      final small = det.coverage < 0.14;
      final blurry = det.sharpness < math.max(5, _maxSharp * 0.5);
      if (dark) {
        hint = _Hint.dark;
      } else if (small) {
        hint = _Hint.closer;
      } else if (!stable) {
        hint = _Hint.hold;
      } else if (blurry) {
        hint = _Hint.blurry;
      } else {
        hint = !settings.autoCapture
            ? _Hint.ready
            : _armed
            ? _Hint.capturing
            : _Hint.next;
      }
      _isReady =
          hint == _Hint.ready || hint == _Hint.capturing || hint == _Hint.next;
      if (hint == _Hint.capturing) {
        _hold += dt / 0.7;
        if (_hold >= 1) {
          _hold = 1;
          unawaited(_capture());
        }
      } else {
        _hold = math.max(0, _hold - dt * 2);
      }
    }
    if (hint != _hint && mounted) setState(() => _hint = hint);
  }

  void _onTick(Duration elapsed) {
    final dt = _lastTick == Duration.zero
        ? 1 / 60
        : (elapsed - _lastTick).inMicroseconds / 1e6;
    _lastTick = elapsed;
    _pulse = (_pulse + dt / 1.6) % 1;
    final target = _target;
    final k = 1 - math.pow(0.0005, dt).toDouble(); // ~12 % je Bild bei 60 Hz
    if (target != null) {
      _shown = _shown == null || _opacity < 0.05
          ? target
          : Quad.lerp(_shown!, target, k.clamp(0.0, 1.0));
    }
    final wantOpacity = target != null && !_capturing ? 1.0 : 0.0;
    _opacity += (wantOpacity - _opacity) * (k * 1.5).clamp(0.0, 1.0);
    final wantReady = _isReady ? 1.0 : 0.0;
    _ready += (wantReady - _ready) * k.clamp(0.0, 1.0);
    if (_mode == _Mode.camera) _overlayTick.value++;
  }

  // ------------------------------------------------------------ Aufnahme

  Future<void> _capture() async {
    final camera = _camera;
    if (_capturing || camera == null || !camera.running) return;
    final l = AppLocalizations.of(context);
    final settings = ref.read(scanSettingsProvider);
    final liveQuad = _missing == 0 ? _target : null;
    final fs = camera.frameSize;
    final aspect = fs == null ? null : fs.width / fs.height;
    setState(() {
      _capturing = true;
      _hint = _Hint.processing;
    });
    Haptics.medium();
    try {
      final still = await camera.grabFrame(1280);
      if (still != null) {
        final img = await toUiImage(still);
        if (!mounted) return;
        setState(() => _frozen = img);
      }
      unawaited(_flash.forward(from: 0));
      var bytes = await camera.capture();
      if (bytes == null) {
        final raw = await camera.grabFrame(kMaxCaptureSide);
        if (raw != null) bytes = await encodeJpeg(raw, quality: 93);
      }
      if (bytes == null) throw StateError('no image');
      // Einen Moment zeigen, dass aufgenommen wurde.
      await Future<void>.delayed(const Duration(milliseconds: 60));
      final page = await ScanPage.fromCapture(
        bytes,
        liveQuad: liveQuad,
        liveAspect: aspect,
        filter: settings.filter,
        paper: ref.read(appearanceProvider).paper,
      );
      if (!mounted) {
        page.dispose();
        return;
      }
      _armed = false;
      _lastCaptureQuad = liveQuad;
      _lastCaptureAt = DateTime.now();
      final retake = _retakeIndex;
      if (retake != null && retake < _pages.length) {
        _pages[retake].dispose();
        _pages[retake] = page;
        _retakeIndex = null;
        await _openReview(retake);
      } else {
        _pages.add(page);
        unawaited(_thumbPop.forward(from: 0));
        Haptics.light();
      }
    } catch (e) {
      debugPrint('Scan capture failed: $e');
      if (mounted) _showMessage(l.scanCaptureFailed);
    } finally {
      _resetTracking();
      final old = _frozen;
      if (mounted) {
        setState(() {
          _capturing = false;
          _frozen = null;
          _hint = _Hint.point;
        });
      }
      old?.dispose();
    }
  }

  Future<void> _importPhoto() async {
    final l = AppLocalizations.of(context);
    final settings = ref.read(scanSettingsProvider);
    final bytes = await pickImage();
    if (bytes == null || !mounted) return;
    setState(() {
      _capturing = true;
      _hint = _Hint.processing;
    });
    try {
      final page = await ScanPage.fromCapture(
        bytes,
        filter: settings.filter,
        paper: ref.read(appearanceProvider).paper,
      );
      if (!mounted) return;
      final retake = _retakeIndex;
      int index;
      if (retake != null && retake < _pages.length) {
        _pages[retake].dispose();
        _pages[retake] = page;
        _retakeIndex = null;
        index = retake;
      } else {
        _pages.add(page);
        index = _pages.length - 1;
      }
      await _openReview(index);
    } catch (e) {
      debugPrint('Scan import failed: $e');
      if (mounted) _showMessage(l.scanCaptureFailed);
    } finally {
      if (mounted) {
        setState(() {
          _capturing = false;
          if (_hint == _Hint.processing) _hint = _Hint.point;
        });
      }
    }
  }

  void _showMessage(String text) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: Text(text), duration: const Duration(seconds: 3)),
    );
  }

  // ------------------------------------------------------------ Modi

  Future<void> _openReview(int index) async {
    await _stopCamera();
    if (!mounted) return;
    setState(() {
      _mode = _Mode.review;
      _reviewIndex = index.clamp(0, math.max(0, _pages.length - 1));
    });
  }

  Future<void> _backToCamera({int? retake}) async {
    if (_system) {
      await _systemScan(retake: retake);
      return;
    }
    setState(() {
      _mode = _Mode.camera;
      _retakeIndex = retake;
    });
    await _startCamera();
  }

  Future<void> _close() async {
    final l = AppLocalizations.of(context);
    if (_pages.isNotEmpty) {
      final discard = await showCupertinoDialog<bool>(
        context: context,
        builder: (ctx) => CupertinoAlertDialog(
          title: Text(l.scanDiscardTitle),
          content: Text(l.scanDiscardBody(_pages.length)),
          actions: [
            CupertinoDialogAction(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l.cancel),
            ),
            CupertinoDialogAction(
              isDestructiveAction: true,
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l.scanDiscard),
            ),
          ],
        ),
      );
      if (discard != true || !mounted) return;
    }
    await _stopCamera();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _save() async {
    if (_pages.isEmpty) return;
    for (var i = 0; i < 200 && _pages.any((p) => p.busy); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    final out = [
      for (final p in _pages)
        if (p.jpeg != null && p.resultSize != null)
          ScanOutput(p.jpeg!, p.resultSize!),
    ];
    await _stopCamera();
    if (mounted) Navigator.of(context).pop(out);
  }

  // ------------------------------------------------------------ Aufbau

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final Widget body = switch (_mode) {
      _Mode.waiting => _waitingView(l),
      _Mode.camera => _cameraView(l),
      _Mode.review => ScanReview(
        key: const ValueKey('review'),
        pages: _pages,
        initialIndex: _reviewIndex,
        onMore: () => _backToCamera(),
        onSave: _save,
        onRetake: (i) => _backToCamera(retake: i),
        onCrop: (i) => setState(() {
          _cropIndex = i;
          _reviewIndex = i;
          _mode = _Mode.corners;
        }),
        onChanged: () => setState(() {}),
      ),
      _Mode.corners => CornerEditor(
        key: const ValueKey('corners'),
        page: _pages[_cropIndex!],
        onCancel: () => setState(() => _mode = _Mode.review),
        onDone: (q) {
          final p = _pages[_cropIndex!];
          p.quad = q;
          p.busy = true;
          setState(() => _mode = _Mode.review);
          p.process().then((_) {
            if (mounted) setState(() {});
          });
        },
      ),
    };
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: ScaffoldMessenger(
        child: Scaffold(
          backgroundColor: ScanColors.background,
          body: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: KeyedSubtree(key: ValueKey(_mode), child: body),
          ),
        ),
      ),
    );
  }

  Widget _cameraView(AppLocalizations l) {
    final camera = _camera;
    return Stack(
      children: [
        Positioned.fill(
          child: _error != null
              ? _errorView(l, _error!)
              : LayoutBuilder(
                  builder: (context, c) {
                    final box = Size(c.maxWidth, c.maxHeight);
                    return Stack(
                      children: [
                        if (camera != null && camera.running)
                          Positioned.fill(child: camera.buildPreview()),
                        Positioned.fill(
                          child: IgnorePointer(
                            child: CustomPaint(
                              painter: _OverlayPainter(this, box),
                            ),
                          ),
                        ),
                        if (_frozen != null)
                          Positioned.fill(
                            child: ColoredBox(
                              color: Colors.black,
                              child: RawImage(
                                image: _frozen,
                                fit: BoxFit.contain,
                              ),
                            ),
                          ),
                        Positioned.fill(
                          child: IgnorePointer(
                            child: AnimatedBuilder(
                              animation: _flash,
                              builder: (_, _) => ColoredBox(
                                color: Colors.white.withValues(
                                  alpha: _flash.isAnimating
                                      ? (1 - _flash.value) * 0.75
                                      : 0,
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (_capturing)
                          const Center(
                            child: CupertinoActivityIndicator(
                              color: Colors.white,
                              radius: 16,
                            ),
                          ),
                      ],
                    );
                  },
                ),
        ),
        Positioned(left: 0, right: 0, top: 0, child: _topBar(l)),
        Positioned(left: 0, right: 0, bottom: 0, child: _bottomBar(l)),
      ],
    );
  }

  String _hintText(AppLocalizations l) => switch (_hint) {
    _Hint.starting => l.scanStarting,
    _Hint.point => l.scanHintPoint,
    _Hint.hold => l.scanHintHold,
    _Hint.closer => l.scanHintCloser,
    _Hint.dark => l.scanHintDark,
    _Hint.blurry => l.scanHintHold,
    _Hint.ready => l.scanHintReady,
    _Hint.next => l.scanHintNext,
    _Hint.capturing => l.scanHintCapturing,
    _Hint.processing => l.scanProcessing,
  };

  Widget _topBar(AppLocalizations l) {
    final camera = _camera;
    final auto = ref.watch(scanSettingsProvider).autoCapture;
    final live = _error == null && (camera?.running ?? false);
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
        child: Column(
          children: [
            Row(
              children: [
                ScanRoundButton(
                  icon: LucideIcons.x,
                  tooltip: l.scanClose,
                  onTap: _close,
                ),
                const Spacer(),
                if (live && camera!.torchAvailable)
                  Padding(
                    padding: const EdgeInsets.only(left: 10),
                    child: ScanRoundButton(
                      icon: camera.torchOn
                          ? LucideIcons.zap
                          : LucideIcons.zapOff,
                      tooltip: l.scanFlash,
                      active: camera.torchOn,
                      onTap: () async {
                        Haptics.selection();
                        await camera.setTorch(!camera.torchOn);
                        if (mounted) setState(() {});
                      },
                    ),
                  ),
                if (live && _multiCam)
                  Padding(
                    padding: const EdgeInsets.only(left: 10),
                    child: ScanRoundButton(
                      icon: LucideIcons.switchCamera,
                      tooltip: l.scanSwitchCamera,
                      onTap: () {
                        Haptics.selection();
                        _startCamera(front: !camera!.front);
                      },
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(left: 10),
                  child: Tooltip(
                    message: auto ? l.scanAutoCaptureOn : l.scanAutoCaptureOff,
                    child: GestureDetector(
                      onTap: () {
                        Haptics.selection();
                        ref
                            .read(scanSettingsProvider.notifier)
                            .setAutoCapture(!auto);
                        _hold = 0;
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: auto
                              ? ScanColors.blue
                              : const Color(0x66000000),
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(color: const Color(0x33FFFFFF)),
                        ),
                        alignment: Alignment.center,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              auto ? LucideIcons.scanLine : LucideIcons.hand,
                              color: Colors.white,
                              size: 18,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              auto ? l.scanAuto : l.scanManual,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_error == null)
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: Container(
                  key: ValueKey(_hint),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: _hint == _Hint.ready || _hint == _Hint.capturing
                        ? ScanColors.blue.withValues(alpha: 0.92)
                        : const Color(0x99000000),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Text(
                    _hintText(l),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _bottomBar(AppLocalizations l) {
    final last = _pages.isEmpty ? null : _pages.last;
    final canShoot =
        _error == null && !_capturing && (_camera?.running ?? false);
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(26, 14, 26, 18),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x00000000), Color(0x99000000)],
          ),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 96,
              child: Align(
                alignment: Alignment.centerLeft,
                child: ScanRoundButton(
                  icon: LucideIcons.images,
                  tooltip: l.scanImport,
                  size: 52,
                  onTap: _capturing ? null : _importPhoto,
                ),
              ),
            ),
            const Spacer(),
            ValueListenableBuilder<int>(
              valueListenable: _overlayTick,
              builder: (_, _, _) => _Shutter(
                enabled: canShoot,
                progress: _hold,
                tooltip: l.scanShutter,
                onTap: () {
                  _hold = 0;
                  _capture();
                },
              ),
            ),
            const Spacer(),
            SizedBox(
              width: 96,
              child: Align(
                alignment: Alignment.centerRight,
                child: last == null
                    ? const SizedBox(width: 56, height: 72)
                    : _thumbButton(l, last),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _thumbButton(AppLocalizations l, ScanPage last) {
    return Tooltip(
      message: l.scanReview,
      child: GestureDetector(
        onTap: _capturing ? null : () => _openReview(_pages.length - 1),
        child: AnimatedBuilder(
          animation: _thumbPop,
          builder: (_, child) {
            final t = _thumbPop.value;
            final s = 1 + 0.18 * math.sin(t * math.pi);
            return Transform.scale(scale: s, child: child);
          },
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 56,
                height: 72,
                decoration: BoxDecoration(
                  color: ScanColors.surface,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.white, width: 2),
                  boxShadow: const [
                    BoxShadow(color: Color(0x66000000), blurRadius: 10),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: last.preview == null
                    ? const CupertinoActivityIndicator(color: Colors.white)
                    : RawImage(image: last.preview, fit: BoxFit.cover),
              ),
              Positioned(
                right: -8,
                top: -8,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 24),
                  height: 24,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: const BoxDecoration(
                    color: ScanColors.blue,
                    borderRadius: BorderRadius.all(Radius.circular(12)),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '${_pages.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _errorView(AppLocalizations l, CameraIssue issue) {
    final text = switch (issue) {
      CameraIssue.denied => l.scanErrDenied,
      CameraIssue.notFound => l.scanErrNotFound,
      CameraIssue.inUse => l.scanErrInUse,
      CameraIssue.unsupported => l.scanErrUnsupported,
      CameraIssue.unknown => l.scanErrUnknown,
    };
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                LucideIcons.cameraOff,
                color: ScanColors.textMuted,
                size: 44,
              ),
              const SizedBox(height: 16),
              Text(
                text,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: ScanColors.text,
                  fontSize: 16,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 22),
              CupertinoButton(
                color: ScanColors.blue,
                borderRadius: BorderRadius.circular(22),
                onPressed: () => _startCamera(),
                child: Text(
                  l.scanTryAgain,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              CupertinoButton(
                onPressed: _importPhoto,
                child: Text(
                  l.scanImport,
                  style: const TextStyle(color: ScanColors.blueBright),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Zeichnet den Erkennungsrahmen über dem Live-Bild.
class _OverlayPainter extends CustomPainter {
  _OverlayPainter(this.s, this.box) : super(repaint: s._overlayTick);

  final _ScannerScreenState s;
  final Size box;

  @override
  void paint(Canvas canvas, Size size) {
    final shown = s._shown;
    final fs = s._camera?.frameSize;
    if (shown == null || fs == null) return;
    final rect = containRect(fs, size);
    final q = shown.map(
      (p) =>
          Offset(rect.left + p.dx * rect.width, rect.top + p.dy * rect.height),
    );
    DetectionFramePainter(
      quad: q,
      opacity: s._opacity,
      ready: s._ready,
      pulse: s._pulse,
    ).paint(canvas, size);
  }

  @override
  bool shouldRepaint(_OverlayPainter old) => true;
}

/// Großer Auslöser; der blaue Ring zeigt den Fortschritt der
/// automatischen Aufnahme.
class _Shutter extends StatefulWidget {
  const _Shutter({
    required this.enabled,
    required this.progress,
    required this.tooltip,
    required this.onTap,
  });

  final bool enabled;
  final double progress;
  final String tooltip;
  final VoidCallback onTap;

  @override
  State<_Shutter> createState() => _ShutterState();
}

class _ShutterState extends State<_Shutter> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.tooltip,
      child: Semantics(
        button: true,
        label: widget.tooltip,
        child: GestureDetector(
          onTapDown: widget.enabled
              ? (_) => setState(() => _down = true)
              : null,
          onTapCancel: () => setState(() => _down = false),
          onTapUp: widget.enabled
              ? (_) {
                  setState(() => _down = false);
                  widget.onTap();
                }
              : null,
          child: AnimatedScale(
            scale: _down ? 0.92 : 1,
            duration: const Duration(milliseconds: 120),
            child: SizedBox(
              width: 82,
              height: 82,
              child: CustomPaint(
                painter: _ShutterPainter(
                  progress: widget.progress,
                  enabled: widget.enabled,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ShutterPainter extends CustomPainter {
  _ShutterPainter({required this.progress, required this.enabled});
  final double progress;
  final bool enabled;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final alpha = enabled ? 1.0 : 0.45;
    canvas.drawCircle(
      c,
      r - 3,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = Colors.white.withValues(alpha: alpha),
    );
    canvas.drawCircle(
      c,
      r - 10,
      Paint()..color = Colors.white.withValues(alpha: alpha),
    );
    if (progress > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r - 3),
        -math.pi / 2,
        2 * math.pi * progress.clamp(0.0, 1.0),
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round
          ..color = ScanColors.blue,
      );
    }
  }

  @override
  bool shouldRepaint(_ShutterPainter old) =>
      old.progress != progress || old.enabled != enabled;
}
