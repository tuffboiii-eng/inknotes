import Flutter
import UIKit
import Vision
import VisionKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "InkTextRecognizer") {
      InkTextRecognizer.register(with: registrar)
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "InkDocumentScanner") {
      InkDocumentScanner.register(with: registrar)
    }
  }
}

/// Texterkennung (Handschrift und Druckschrift) mit Apples Vision-Framework.
/// Läuft komplett auf dem Gerät, ohne Download und ohne Internet.
///
/// Kanal „inknotes/ocr“, Methode „recognize“ mit `png` (Bytes) und optional
/// `languages`. Antwort: Liste von Zeilen mit `text` und dem Rahmen
/// `x`, `y`, `w`, `h` relativ zur Bildgröße (0…1, Ursprung oben links).
final class InkTextRecognizer: NSObject, FlutterPlugin {
  private let queue = DispatchQueue(label: "inknotes.ocr", qos: .utility)

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "inknotes/ocr",
      binaryMessenger: registrar.messenger()
    )
    registrar.addMethodCallDelegate(InkTextRecognizer(), channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "isAvailable":
      result(true)
    case "recognize":
      recognize(call.arguments, result: result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func recognize(_ arguments: Any?, result: @escaping FlutterResult) {
    guard let args = arguments as? [String: Any],
          let png = args["png"] as? FlutterStandardTypedData,
          let image = UIImage(data: png.data)?.cgImage
    else {
      result(FlutterError(code: "bad_args", message: "Kein Bild", details: nil))
      return
    }
    let wanted = args["languages"] as? [String] ?? ["de-DE", "en-US"]

    queue.async {
      let request = VNRecognizeTextRequest()
      request.recognitionLevel = .accurate
      request.usesLanguageCorrection = true
      if let supported = try? request.supportedRecognitionLanguages() {
        let langs = wanted.filter { supported.contains($0) }
        if !langs.isEmpty { request.recognitionLanguages = langs }
      }

      var lines: [[String: Any]] = []
      do {
        let handler = VNImageRequestHandler(cgImage: image, options: [:])
        try handler.perform([request])
        for observation in request.results ?? [] {
          guard let candidate = observation.topCandidates(1).first else { continue }
          let box = observation.boundingBox
          lines.append([
            "text": candidate.string,
            "x": Double(box.minX),
            "y": Double(1 - box.maxY),
            "w": Double(box.width),
            "h": Double(box.height),
            "c": Double(candidate.confidence),
          ])
        }
        DispatchQueue.main.async { result(lines) }
      } catch {
        DispatchQueue.main.async {
          result(FlutterError(
            code: "ocr_failed",
            message: error.localizedDescription,
            details: nil
          ))
        }
      }
    }
  }
}

/// Apples Dokumentenscanner (VisionKit, wie in der Notizen-App): volle
/// Kameraauflösung, Live-Kantenerkennung, automatische Aufnahme und
/// Entzerrung – auf dem Gerät, ohne Internet.
///
/// Kanal „inknotes/docscan“: `isAvailable` → Bool, `scan` → Liste von
/// JPEG-Bytes (eine pro Seite) oder nil bei Abbruch.
final class InkDocumentScanner: NSObject, FlutterPlugin,
  VNDocumentCameraViewControllerDelegate
{
  private var pending: FlutterResult?

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "inknotes/docscan",
      binaryMessenger: registrar.messenger()
    )
    registrar.addMethodCallDelegate(InkDocumentScanner(), channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "isAvailable":
      result(VNDocumentCameraViewController.isSupported)
    case "scan":
      scan(result: result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func scan(result: @escaping FlutterResult) {
    guard VNDocumentCameraViewController.isSupported else {
      result(FlutterError(code: "unsupported", message: nil, details: nil))
      return
    }
    guard pending == nil else {
      result(FlutterError(code: "busy", message: nil, details: nil))
      return
    }
    guard let top = InkDocumentScanner.topViewController() else {
      result(FlutterError(code: "no_view", message: nil, details: nil))
      return
    }
    pending = result
    let controller = VNDocumentCameraViewController()
    controller.delegate = self
    controller.modalPresentationStyle = .fullScreen
    top.present(controller, animated: true)
  }

  private static func topViewController() -> UIViewController? {
    let windows = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap { $0.windows }
    var vc = (windows.first(where: { $0.isKeyWindow }) ?? windows.first)?.rootViewController
    while let presented = vc?.presentedViewController {
      vc = presented
    }
    return vc
  }

  /// Dreht die Pixel in die Anzeigerichtung (JPEG ohne EXIF-Drehung).
  private static func upright(_ image: UIImage) -> UIImage {
    if image.imageOrientation == .up { return image }
    let format = UIGraphicsImageRendererFormat.default()
    format.scale = 1
    let size = CGSize(
      width: image.size.width * image.scale,
      height: image.size.height * image.scale
    )
    return UIGraphicsImageRenderer(size: size, format: format).image { _ in
      image.draw(in: CGRect(origin: .zero, size: size))
    }
  }

  private func finish(_ value: Any?) {
    let result = pending
    pending = nil
    result?(value)
  }

  func documentCameraViewController(
    _ controller: VNDocumentCameraViewController,
    didFinishWith scan: VNDocumentCameraScan
  ) {
    var images: [UIImage] = []
    for i in 0..<scan.pageCount {
      images.append(scan.imageOfPage(at: i))
    }
    controller.dismiss(animated: true)
    DispatchQueue.global(qos: .userInitiated).async {
      let pages: [FlutterStandardTypedData] = images.compactMap { image in
        guard let data = InkDocumentScanner.upright(image)
          .jpegData(compressionQuality: 0.93)
        else { return nil }
        return FlutterStandardTypedData(bytes: data)
      }
      DispatchQueue.main.async { self.finish(pages) }
    }
  }

  func documentCameraViewControllerDidCancel(
    _ controller: VNDocumentCameraViewController
  ) {
    controller.dismiss(animated: true)
    finish(nil)
  }

  func documentCameraViewController(
    _ controller: VNDocumentCameraViewController,
    didFailWithError error: Error
  ) {
    controller.dismiss(animated: true)
    finish(FlutterError(
      code: "failed",
      message: error.localizedDescription,
      details: nil
    ))
  }
}
