import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:ui';

import 'package:web/web.dart' as web;

import 'web_pen_types.dart';

export 'web_pen_types.dart';

/// Liest den Apple Pencil direkt aus den Pointer-Events des Browsers.
///
/// Flutter im Browser leitet „Stift unten/oben“ aus dem `buttons`-Feld ab.
/// Safari liefert das beim Pencil nicht immer passend – dann endet ein
/// Strich mittendrin oder der nächste Buchstabe hängt am vorigen. Hier
/// zählen nur `pointerdown`, `pointerup` und `pointercancel` selbst.
abstract final class WebPen {
  static bool get supported => true;

  static final _listeners = <PenListener>[];
  static bool _installed = false;
  static bool _down = false;
  static DateTime _upAt = DateTime.fromMillisecondsSinceEpoch(0);
  static Offset _last = Offset.zero;
  static double _lastPressure = 0.5;
  static Duration _lastTime = Duration.zero;
  static web.Element? _host;

  static void add(PenListener l) {
    _install();
    _listeners.add(l);
  }

  static void remove(PenListener l) => _listeners.remove(l);

  static void _install() {
    if (_installed) return;
    _installed = true;
    final opts = web.AddEventListenerOptions(capture: true, passive: true);
    void on(String type, void Function(web.PointerEvent) f) =>
        web.window.addEventListener(
          type,
          ((web.Event e) {
            final p = e as web.PointerEvent;
            if (p.pointerType == 'pen') f(p);
          }).toJS,
          opts,
        );
    on('pointerdown', (e) {
      // Ein neues Aufsetzen beendet einen Strich, dessen Abheben fehlte.
      if (_down) _emit(PenPhase.up, _last, _lastPressure, _lastTime);
      _down = true;
      _host = null;
      _emitEvent(PenPhase.down, e);
    });
    on('pointermove', (e) {
      if (!_down) {
        // Aufsetzen verpasst, der Stift drückt aber schon (Druck > 0):
        // Strich trotzdem beginnen. Kurz nach dem Abheben nachgereichte
        // Bewegungen zählen nicht, sonst entstünden Punkte.
        final sinceUp = DateTime.now().difference(_upAt);
        if (e.pressure <= 0 || sinceUp < const Duration(milliseconds: 80)) {
          return;
        }
        _down = true;
        _host = null;
        _emitEvent(PenPhase.down, e);
        return;
      }
      final list = (e as JSObject).has('getCoalescedEvents')
          ? e.getCoalescedEvents().toDart
          : const <web.PointerEvent>[];
      if (list.isEmpty) {
        _emitEvent(PenPhase.move, e);
      } else {
        for (final c in list) {
          _emitEvent(PenPhase.move, c, fallbackPressure: e.pressure);
        }
      }
    });
    on('pointerup', (e) {
      _upAt = DateTime.now();
      if (!_down) return;
      _down = false;
      _emitEvent(PenPhase.up, e);
    });
    on('pointercancel', (e) {
      _upAt = DateTime.now();
      if (!_down) return;
      _down = false;
      // Safari bricht Stift-Striche manchmal ab; der Strich bleibt erhalten.
      _emit(PenPhase.up, _last, _lastPressure, _lastTime);
    });
  }

  static void _emitEvent(
    PenPhase phase,
    web.PointerEvent e, {
    double? fallbackPressure,
  }) {
    final host = _host ??= web.document.querySelector('flutter-view');
    var x = e.clientX.toDouble();
    var y = e.clientY.toDouble();
    if (host != null) {
      final r = host.getBoundingClientRect();
      x -= r.left;
      y -= r.top;
    }
    var pressure = e.pressure.toDouble();
    if (pressure <= 0 && phase != PenPhase.up) {
      pressure = (fallbackPressure ?? 0) > 0
          ? fallbackPressure!
          : _lastPressure;
    }
    final time = Duration(microseconds: (e.timeStamp * 1000).round());
    _emit(phase, Offset(x, y), pressure, time);
  }

  static void _emit(PenPhase phase, Offset pos, double pressure, Duration t) {
    _last = pos;
    if (pressure > 0) _lastPressure = pressure;
    _lastTime = t;
    final s = PenSample(phase, pos, pressure, t);
    for (final l in List.of(_listeners)) {
      l(s);
    }
  }
}
