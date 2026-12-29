import Foundation
import ImageIO
import Vision

#if os(macOS)
  import FlutterMacOS
#else
  import Flutter
#endif

/// Reads the text of a photo with the Vision framework of Apple.
enum AppleText {
  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "kabinett/text", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard call.method == "read", let photo = call.arguments as? FlutterStandardTypedData else {
        result(FlutterMethodNotImplemented)
        return
      }
      DispatchQueue.global(qos: .userInitiated).async {
        let answer: Any
        do {
          answer = try read(photo.data)
        } catch {
          answer = FlutterError(code: "text", message: error.localizedDescription, details: nil)
        }
        DispatchQueue.main.async { result(answer) }
      }
    }
  }

  /// Gives the lines, with the largest text first.
  private static func read(_ photo: Data) throws -> [String] {
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    if #available(iOS 16.0, macOS 13.0, *) {
      request.automaticallyDetectsLanguage = true
    }
    try VNImageRequestHandler(data: photo, orientation: orientation(of: photo)).perform([request])
    return (request.results ?? [])
      .sorted { $0.boundingBox.height > $1.boundingBox.height }
      .compactMap { $0.topCandidates(1).first?.string }
  }

  private static func orientation(of photo: Data) -> CGImagePropertyOrientation {
    guard let source = CGImageSourceCreateWithData(photo as CFData, nil),
      let values = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
      let number = values[kCGImagePropertyOrientation] as? UInt32
    else { return .up }
    return CGImagePropertyOrientation(rawValue: number) ?? .up
  }
}
