import Flutter
import UIKit
import Vision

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
