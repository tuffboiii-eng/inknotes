import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:ui';

import 'package:web/web.dart' as web;

import 'web_pen_types.dart';

export 'web_pen_types.dart';

/// Liest den Apple Pencil direkt aus den Pointer-Events des Browsers –
/// genauso wie Berührungen mit dem Finger: jede Berührung ist ein eigener
/// Strich mit eigener Kennung, und ein „Abheben“ beendet nur die Berührung,
/// zu der es gehört.
///
/// Flutter im Browser führt den Stift dagegen als ein einziges Gerät und
/// leitet „unten/oben“ aus dem `buttons`-Feld ab. Safari meldet beim Pencil
/// `buttons` nicht immer passend und das Abheben manchmal erst, wenn der
/// Stift schon wieder aufsetzt – dann brachen Striche ab oder der nächste
/// Strich wurde sofort beendet.
abstract final class WebPen {
  static bool get supported => true;

  static final _listeners = <PenListener>[];
  static bool _installed = false;

  /// Laufende Berührung: Kennung des Browsers und Zeitpunkt des Aufsetzens.
  static int? _activeId;
  static double _downStamp = 0;
  static double _lastUpStamp = -1e9;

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
      // Der Stift setzt neu auf: eine noch offene Berührung ist vorbei.
      if (_activeId != null) {
        _emit(PenPhase.up, _last, _lastPressure, _lastTime);
      }
      _begin(e);
    });

    on('pointermove', (e) {
      if (_activeId == null) {
        // Aufsetzen verpasst, der Stift drückt aber schon: Strich beginnen.
        // Kurz nach einem Abheben nachgereichte Bewegungen zählen nicht.
        if (e.pressure <= 0 || e.timeStamp - _lastUpStamp < 80) return;
        _begin(e);
        return;
      }
      if (!_belongs(e)) return;
      final list = (e as JSObject).has('getCoalescedEvents')
          ? e.getCoalescedEvents().toDart
          : const <web.PointerEvent>[];
      if (list.isEmpty) {
        _emitEvent(PenPhase.move, e);
      } else {
        for (final c in list) {
          if (c.timeStamp < _downStamp) continue;
          _emitEvent(PenPhase.move, c, fallbackPressure: e.pressure);
        }
      }
    });

    void end(web.PointerEvent e) {
      if (_activeId == null || !_belongs(e)) return;
      // Der Stift hebt dort ab, wo er zuletzt war. Ein „Abheben“ weit weg
      // davon stammt von der vorigen Berührung.
      if ((_viewPos(e) - _last).distance > 40) return;
      _activeId = null;
      _lastUpStamp = e.timeStamp.toDouble();
      // Auch ein Abbruch durch Safari behält den Strich (wie beim Finger
      // entscheidet die Leinwand, was mit ihm passiert).
      _emitEvent(PenPhase.up, e);
    }

    on('pointerup', end);
    on('pointercancel', end);
  }

  static void _begin(web.PointerEvent e) {
    _activeId = e.pointerId;
    _downStamp = e.timeStamp.toDouble();
    _host = null;
    _emitEvent(PenPhase.down, e);
  }

  /// Gehört das Ereignis zur laufenden Berührung? Andere Kennung oder ein
  /// Zeitstempel vor dem Aufsetzen heißt: es ist ein verspätetes Ereignis
  /// der vorigen Berührung.
  static bool _belongs(web.PointerEvent e) =>
      e.pointerId == _activeId && e.timeStamp >= _downStamp;

  static void _emitEvent(
    PenPhase phase,
    web.PointerEvent e, {
    double? fallbackPressure,
  }) {
    var pressure = e.pressure.toDouble();
    if (pressure <= 0 && phase != PenPhase.up) {
      pressure = (fallbackPressure ?? 0) > 0
          ? fallbackPressure!
          : _lastPressure;
    }
    final time = Duration(microseconds: (e.timeStamp * 1000).round());
    _emit(phase, _viewPos(e), pressure, time);
  }

  static Offset _viewPos(web.PointerEvent e) {
    final host = _host ??= web.document.querySelector('flutter-view');
    var x = e.clientX.toDouble();
    var y = e.clientY.toDouble();
    if (host != null) {
      final r = host.getBoundingClientRect();
      x -= r.left;
      y -= r.top;
    }
    return Offset(x, y);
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
