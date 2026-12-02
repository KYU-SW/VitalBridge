import Cocoa
import FlutterMacOS
import ImageIO
import Vision

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)
    registerTextRecognition(with: flutterViewController.engine.binaryMessenger)

    super.awakeFromNib()
  }

  private func registerTextRecognition(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "vitalbridge/text_recognition",
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler { call, result in
      guard call.method == "recognize" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let image = call.arguments as? FlutterStandardTypedData else {
        result(FlutterError(code: "invalid_image", message: nil, details: nil))
        return
      }

      let data = image.data
      DispatchQueue.global(qos: .userInitiated).async {
        do {
          let request = VNRecognizeTextRequest()
          request.recognitionLevel = .accurate
          request.usesLanguageCorrection = false
          let supported = try request.supportedRecognitionLanguages()
          let languages = ["ko-KR", "en-US"].filter { supported.contains($0) }
          if !languages.isEmpty {
            request.recognitionLanguages = languages
          }

          let source = CGImageSourceCreateWithData(data as CFData, nil)
          let properties = source.flatMap {
            CGImageSourceCopyPropertiesAtIndex($0, 0, nil) as? [CFString: Any]
          }
          let rawOrientation = properties?[kCGImagePropertyOrientation] as? UInt32
          let orientation = rawOrientation.flatMap(CGImagePropertyOrientation.init(rawValue:)) ?? .up
          let handler = VNImageRequestHandler(data: data, orientation: orientation, options: [:])
          try handler.perform([request])

          let text = (request.results ?? []).compactMap {
            $0.topCandidates(1).first?.string
          }.joined(separator: "\n")
          DispatchQueue.main.async { result(text) }
        } catch {
          DispatchQueue.main.async {
            result(FlutterError(code: "recognition_failed", message: nil, details: nil))
          }
        }
      }
    }
  }
}
