import 'dart:math' as math;
import 'dart:typed_data';

/// Farbbild im Format RGBA8888, zeilenweise ohne Zwischenraum.
class RgbaImage {
  RgbaImage(this.width, this.height, this.data)
    : assert(data.length >= width * height * 4);

  factory RgbaImage.blank(int width, int height) =>
      RgbaImage(width, height, Uint8List(width * height * 4));

  final int width;
  final int height;
  final Uint8List data;

  int get longSide => math.max(width, height);
}

/// Graustufenbild (ein Byte je Pixel).
class GrayImage {
  GrayImage(this.width, this.height, this.data);

  factory GrayImage.blank(int width, int height) =>
      GrayImage(width, height, Uint8List(width * height));

  final int width;
  final int height;
  final Uint8List data;

  int at(int x, int y) => data[y * width + x];

  /// Bilinear interpoliert, außerhalb des Bildes am Rand geklemmt.
  double sample(double x, double y) {
    final xc = x.clamp(0.0, width - 1.001);
    final yc = y.clamp(0.0, height - 1.001);
    final x0 = xc.floor(), y0 = yc.floor();
    final fx = xc - x0, fy = yc - y0;
    final i = y0 * width + x0;
    final a = data[i], b = data[i + 1];
    final c = data[i + width], d = data[i + width + 1];
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy;
  }
}

/// Helligkeit (Rec. 601, ganzzahlig).
int luma(int r, int g, int b) => (r * 77 + g * 150 + b * 29) >> 8;

/// Verkleinert so, dass die längere Seite höchstens [maxSide] ist
/// (Flächenmittel, damit nichts flimmert). Größere Bilder bleiben gleich.
RgbaImage downscaleRgba(RgbaImage src, int maxSide) {
  if (src.longSide <= maxSide) return src;
  final s = maxSide / src.longSide;
  final w = math.max(1, (src.width * s).round());
  final h = math.max(1, (src.height * s).round());
  final out = Uint8List(w * h * 4);
  final sx = src.width / w, sy = src.height / h;
  final d = src.data;
  for (var y = 0; y < h; y++) {
    final y0 = (y * sy).floor();
    final y1 = math.max(y0 + 1, ((y + 1) * sy).floor()).clamp(1, src.height);
    for (var x = 0; x < w; x++) {
      final x0 = (x * sx).floor();
      final x1 = math.max(x0 + 1, ((x + 1) * sx).floor()).clamp(1, src.width);
      var r = 0, g = 0, b = 0, a = 0, n = 0;
      // Höchstens 4×4 Stützstellen je Zielpixel – schnell genug und glatt.
      final stepY = math.max(1, (y1 - y0) ~/ 4);
      final stepX = math.max(1, (x1 - x0) ~/ 4);
      for (var yy = y0; yy < y1; yy += stepY) {
        var i = (yy * src.width + x0) * 4;
        for (var xx = x0; xx < x1; xx += stepX) {
          r += d[i];
          g += d[i + 1];
          b += d[i + 2];
          a += d[i + 3];
          n++;
          i += 4 * stepX;
        }
      }
      final o = (y * w + x) * 4;
      out[o] = r ~/ n;
      out[o + 1] = g ~/ n;
      out[o + 2] = b ~/ n;
      out[o + 3] = a ~/ n;
    }
  }
  return RgbaImage(w, h, out);
}

GrayImage toGray(RgbaImage src) {
  final n = src.width * src.height;
  final out = Uint8List(n);
  final d = src.data;
  for (var i = 0, j = 0; i < n; i++, j += 4) {
    out[i] = luma(d[j], d[j + 1], d[j + 2]);
  }
  return GrayImage(src.width, src.height, out);
}

/// Kastenfilter mit Radius [r] (getrennt horizontal/vertikal).
GrayImage boxBlur(GrayImage src, int r) {
  if (r <= 0) return src;
  final w = src.width, h = src.height;
  final tmp = Uint8List(w * h);
  final out = Uint8List(w * h);
  final s = src.data;
  for (var y = 0; y < h; y++) {
    final row = y * w;
    var sum = 0;
    for (var x = -r; x <= r; x++) {
      sum += s[row + x.clamp(0, w - 1)];
    }
    final n = 2 * r + 1;
    for (var x = 0; x < w; x++) {
      tmp[row + x] = sum ~/ n;
      sum +=
          s[row + (x + r + 1).clamp(0, w - 1)] -
          s[row + (x - r).clamp(0, w - 1)];
    }
  }
  for (var x = 0; x < w; x++) {
    var sum = 0;
    for (var y = -r; y <= r; y++) {
      sum += tmp[y.clamp(0, h - 1) * w + x];
    }
    final n = 2 * r + 1;
    for (var y = 0; y < h; y++) {
      out[y * w + x] = sum ~/ n;
      sum +=
          tmp[(y + r + 1).clamp(0, h - 1) * w + x] -
          tmp[(y - r).clamp(0, h - 1) * w + x];
    }
  }
  return GrayImage(w, h, out);
}

/// Schwellwert nach Otsu für ein 8-Bit-Histogramm.
int otsu(List<int> hist) {
  var total = 0, sum = 0;
  for (var i = 0; i < 256; i++) {
    total += hist[i];
    sum += i * hist[i];
  }
  if (total == 0) return 128;
  var sumB = 0, wB = 0;
  var best = 0.0;
  var t = 128;
  for (var i = 0; i < 256; i++) {
    wB += hist[i];
    if (wB == 0) continue;
    final wF = total - wB;
    if (wF == 0) break;
    sumB += i * hist[i];
    final mB = sumB / wB;
    final mF = (sum - sumB) / wF;
    final between = wB * wF * (mB - mF) * (mB - mF);
    if (between > best) {
      best = between;
      t = i;
    }
  }
  return t;
}

/// Dreht um [quarterTurns] × 90° im Uhrzeigersinn.
RgbaImage rotateQuarter(RgbaImage src, int quarterTurns) {
  final q = quarterTurns % 4;
  if (q == 0) return src;
  final w = src.width, h = src.height;
  final ow = q == 2 ? w : h;
  final oh = q == 2 ? h : w;
  final out = Uint8List(ow * oh * 4);
  final sd = src.data.offsetInBytes % 4 == 0
      ? src.data
      : Uint8List.fromList(src.data);
  final s = Uint32List.view(sd.buffer, sd.offsetInBytes, w * h);
  final o = Uint32List.view(out.buffer, 0, ow * oh);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final int nx, ny;
      switch (q) {
        case 1:
          nx = h - 1 - y;
          ny = x;
        case 2:
          nx = w - 1 - x;
          ny = h - 1 - y;
        default:
          nx = y;
          ny = w - 1 - x;
      }
      o[ny * ow + nx] = s[y * w + x];
    }
  }
  return RgbaImage(ow, oh, out);
}
