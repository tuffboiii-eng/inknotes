import 'dart:async';
import 'dart:ui' show Offset;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:record/record.dart';

import '../../../data/library_repository.dart';
import 'recording_io.dart' if (dart.library.js_interop) 'recording_web.dart';

/// Audioaufnahmen eines Notizbuchs: aufnehmen, auflisten, abspielen, löschen.
/// Die Aufnahmen liegen als Anhänge im Notizbuch (und damit im Backup).
class RecorderModel extends ChangeNotifier {
  RecorderModel._();
  static final instance = RecorderModel._();

  LibraryRepository? _repo;
  String? _notebookId;

  AudioRecorder? _recorder;
  AudioPlayer? _player;

  bool recording = false;
  bool paused = false;
  bool busy = false;
  bool denied = false;
  Duration elapsed = Duration.zero;
  final _watch = Stopwatch();
  Timer? _tick;
  String _mime = 'audio/mp4';

  List<RecordingInfo> recordings = const [];

  String? playingId;
  bool playing = false;
  Duration playPos = Duration.zero;
  Duration playLen = Duration.zero;
  final List<StreamSubscription<dynamic>> _subs = [];

  /// Kartenposition (linke obere Ecke).
  Offset? position;

  void changed() => notifyListeners();

  /// Verbindet das Modell mit dem geöffneten Notizbuch.
  Future<void> attach(LibraryRepository repo, String notebookId) async {
    if (_notebookId == notebookId && _repo == repo) return;
    await detach();
    _repo = repo;
    _notebookId = notebookId;
    await refresh();
  }

  Future<void> refresh() async {
    final repo = _repo, id = _notebookId;
    if (repo == null || id == null) return;
    recordings = await repo.listRecordings(id);
    notifyListeners();
  }

  /// Beendet alles (Notizbuch geschlossen): eine laufende Aufnahme wird
  /// noch gespeichert.
  Future<void> detach() async {
    if (recording) await stop();
    await _stopPlayback();
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
    await _player?.dispose();
    _player = null;
    await _recorder?.dispose();
    _recorder = null;
    _repo = null;
    _notebookId = null;
    recordings = const [];
    denied = false;
  }

  Future<void> start() async {
    if (recording || busy || _notebookId == null) return;
    busy = true;
    notifyListeners();
    try {
      await _stopPlayback();
      final rec = _recorder ??= AudioRecorder();
      if (!await rec.hasPermission()) {
        denied = true;
        return;
      }
      denied = false;
      var encoder = AudioEncoder.aacLc;
      var ext = 'm4a';
      _mime = 'audio/mp4';
      if (kIsWeb && !await rec.isEncoderSupported(AudioEncoder.aacLc)) {
        encoder = AudioEncoder.opus;
        ext = 'webm';
        _mime = 'audio/webm';
      }
      await rec.start(
        RecordConfig(encoder: encoder, numChannels: 1),
        path: await newRecordingPath(ext),
      );
      recording = true;
      paused = false;
      _watch
        ..reset()
        ..start();
      elapsed = Duration.zero;
      _tick = Timer.periodic(const Duration(milliseconds: 250), (_) {
        elapsed = _watch.elapsed;
        notifyListeners();
      });
    } catch (e) {
      debugPrint('Aufnahme fehlgeschlagen: $e');
      recording = false;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> togglePause() async {
    final rec = _recorder;
    if (!recording || rec == null) return;
    if (paused) {
      await rec.resume();
      _watch.start();
    } else {
      await rec.pause();
      _watch.stop();
    }
    paused = !paused;
    notifyListeners();
  }

  Future<void> stop() async {
    final rec = _recorder;
    if (!recording || rec == null) return;
    busy = true;
    _tick?.cancel();
    _watch.stop();
    final length = _watch.elapsed;
    recording = false;
    paused = false;
    notifyListeners();
    try {
      final where = await rec.stop();
      final bytes = where == null ? null : await takeRecording(where);
      final repo = _repo, id = _notebookId;
      if (bytes != null && bytes.isNotEmpty && repo != null && id != null) {
        await repo.addRecording(
          id,
          bytes,
          mime: _mime,
          durationMs: length.inMilliseconds,
        );
        await refresh();
      }
    } catch (e) {
      debugPrint('Aufnahme konnte nicht gespeichert werden: $e');
    } finally {
      busy = false;
      elapsed = Duration.zero;
      notifyListeners();
    }
  }

  AudioPlayer _ensurePlayer() {
    final existing = _player;
    if (existing != null) return existing;
    final p = AudioPlayer();
    _subs
      ..add(
        p.onPositionChanged.listen((d) {
          playPos = d;
          notifyListeners();
        }),
      )
      ..add(
        p.onDurationChanged.listen((d) {
          playLen = d;
          notifyListeners();
        }),
      )
      ..add(
        p.onPlayerComplete.listen((_) {
          playing = false;
          playPos = Duration.zero;
          notifyListeners();
        }),
      );
    return _player = p;
  }

  /// Startet/pausiert die Wiedergabe einer Aufnahme.
  Future<void> togglePlay(RecordingInfo r) async {
    if (recording) return;
    final p = _ensurePlayer();
    try {
      if (playingId == r.id) {
        if (playing) {
          await p.pause();
        } else {
          await p.resume();
        }
        playing = !playing;
        notifyListeners();
        return;
      }
      await p.stop();
      final bytes = await _repo?.loadAsset(_notebookId!, r.id);
      if (bytes == null) return;
      playingId = r.id;
      playPos = Duration.zero;
      playLen = r.duration;
      await p.setSourceBytes(bytes, mimeType: r.mime);
      await p.resume();
      playing = true;
    } catch (e) {
      debugPrint('Wiedergabe fehlgeschlagen: $e');
      playing = false;
    }
    notifyListeners();
  }

  Future<void> seek(double fraction) async {
    final p = _player;
    if (p == null || playingId == null) return;
    final to = playLen * fraction.clamp(0.0, 1.0);
    await p.seek(to);
    playPos = to;
    notifyListeners();
  }

  Future<void> _stopPlayback() async {
    if (playingId == null) return;
    try {
      await _player?.stop();
    } catch (_) {}
    playingId = null;
    playing = false;
    playPos = Duration.zero;
  }

  Future<void> delete(RecordingInfo r) async {
    if (playingId == r.id) await _stopPlayback();
    final repo = _repo, id = _notebookId;
    if (repo == null || id == null) return;
    await repo.deleteAsset(id, r.id);
    await refresh();
  }
}
