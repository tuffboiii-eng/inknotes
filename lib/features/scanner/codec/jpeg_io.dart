import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as im;

import '../cv/raster.dart';

Future<Uint8List> encodeJpeg(RgbaImage img, int quality) =>
    compute(_encode, (img, quality));

Uint8List _encode((RgbaImage, int) a) {
  final (img, quality) = a;
  final image = im.Image.fromBytes(
    width: img.width,
    height: img.height,
    bytes: img.data.buffer,
    bytesOffset: img.data.offsetInBytes,
    numChannels: 4,
    order: im.ChannelOrder.rgba,
  );
  return im.encodeJpg(image, quality: quality);
}
