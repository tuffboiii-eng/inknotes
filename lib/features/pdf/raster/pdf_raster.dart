/// PDF-Rasterung: im Browser direkt mit pdf.js, auf dem iPad nativ
/// (PDFKit/CoreGraphics über das `printing`-Paket).
library;

export 'pdf_raster_io.dart' if (dart.library.js_interop) 'pdf_raster_web.dart';
