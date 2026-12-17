import 'dart:ui';

enum PenPhase { down, move, up, cancel }

/// Ein Stift-Ereignis direkt aus dem Browser (Koordinaten in logischen
/// Pixeln relativ zur Flutter-Ansicht).
class PenSample {
  const PenSample(this.phase, this.position, this.pressure, this.timeStamp);

  final PenPhase phase;
  final Offset position;
  final double pressure;
  final Duration timeStamp;
}

typedef PenListener = void Function(PenSample sample);
