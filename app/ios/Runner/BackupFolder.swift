import Flutter
import UIKit
import UniformTypeIdentifiers

/// Opens a folder of the Files app that the user selected.
///
/// The system gives a bookmark. The app opens the folder again with it.
final class BackupFolder: NSObject, UIDocumentPickerDelegate {
  static let shared = BackupFolder()

  private var picked: FlutterResult?
  private let queue = DispatchQueue(label: "kabinett.folder")

  func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "kabinett/folder", binaryMessenger: messenger)
    channel.setMethodCallHandler { [self] call, result in
      if call.method == "pick" {
        pick(result)
        return
      }
      guard let input = call.arguments as? [String: Any],
        let bookmark = input["bookmark"] as? String,
        let path = input["path"] as? String
      else {
        result(FlutterMethodNotImplemented)
        return
      }
      let bytes = (input["bytes"] as? FlutterStandardTypedData)?.data
      queue.async {
        let answer = self.run(call.method, bookmark, path, bytes)
        DispatchQueue.main.async { result(answer) }
      }
    }
  }

  private func fault(_ text: String) -> FlutterError {
    FlutterError(code: "folder", message: text, details: nil)
  }

  // MARK: Select a folder

  private func pick(_ result: @escaping FlutterResult) {
    let window = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap(\.windows)
      .first(where: \.isKeyWindow)
    guard picked == nil, var top = window?.rootViewController else {
      result(fault("The app cannot show the folder list"))
      return
    }
    while let next = top.presentedViewController { top = next }
    picked = result
    let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.folder])
    picker.delegate = self
    top.present(picker, animated: true)
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    picked?(nil)
    picked = nil
  }

  func documentPicker(
    _ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]
  ) {
    defer { picked = nil }
    guard let url = urls.first else {
      picked?(nil)
      return
    }
    let open = url.startAccessingSecurityScopedResource()
    defer { if open { url.stopAccessingSecurityScopedResource() } }
    do {
      let bookmark = try url.bookmarkData().base64EncodedString()
      picked?(["bookmark": bookmark, "name": url.lastPathComponent])
    } catch {
      picked?(fault(error.localizedDescription))
    }
  }

  // MARK: Use the folder

  private func run(_ method: String, _ bookmark: String, _ path: String, _ bytes: Data?) -> Any? {
    do {
      var isStale = false
      guard let data = Data(base64Encoded: bookmark) else { throw CocoaError(.fileNoSuchFile) }
      let root = try URL(resolvingBookmarkData: data, bookmarkDataIsStale: &isStale)
      let open = root.startAccessingSecurityScopedResource()
      defer { if open { root.stopAccessingSecurityScopedResource() } }
      let parts = path.split(separator: "/")
      if parts.contains("..") { throw CocoaError(.fileReadInvalidFileName) }
      let url = parts.reduce(root) { $0.appendingPathComponent(String($1)) }
      let files = FileManager.default
      switch method {
      case "list":
        if !files.fileExists(atPath: root.path) { throw CocoaError(.fileNoSuchFile) }
        if !files.fileExists(atPath: url.path) { return [String]() }
        return try files.contentsOfDirectory(atPath: url.path)
      case "lengths":
        if !files.fileExists(atPath: root.path) { throw CocoaError(.fileNoSuchFile) }
        if !files.fileExists(atPath: url.path) { return [String: Int]() }
        var lengths: [String: Int] = [:]
        let keys: Set<URLResourceKey> = [.fileSizeKey, .isRegularFileKey]
        for file in try files.contentsOfDirectory(
          at: url, includingPropertiesForKeys: Array(keys))
        {
          let values = try file.resourceValues(forKeys: keys)
          if values.isRegularFile == true { lengths[file.lastPathComponent] = values.fileSize }
        }
        return lengths
      case "read":
        return try read(url).map(FlutterStandardTypedData.init(bytes:))
      case "write":
        try files.createDirectory(
          at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try (bytes ?? Data()).write(to: url, options: .atomic)
        return nil
      case "delete":
        if files.fileExists(atPath: url.path) { try files.removeItem(at: url) }
        return nil
      default:
        return FlutterMethodNotImplemented
      }
    } catch {
      return fault(error.localizedDescription)
    }
  }

  /// Waits for a file that is only in the cloud.
  private func read(_ url: URL) throws -> Data? {
    var fault: NSError?
    var answer: Result<Data?, Error> = .success(nil)
    NSFileCoordinator().coordinate(readingItemAt: url, error: &fault) { place in
      answer = Result { try Data(contentsOf: place) }
    }
    do {
      if let fault { throw fault }
      return try answer.get()
    } catch CocoaError.fileReadNoSuchFile, CocoaError.fileNoSuchFile {
      return nil
    }
  }
}
