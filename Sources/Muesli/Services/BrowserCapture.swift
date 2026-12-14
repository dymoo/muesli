import AppKit
import ScreenCaptureKit
import Vision

enum Browser {
  private static let exactNames: Set<String> = [
    "safari", "chrome", "firefox", "edge", "arc", "brave", "vivaldi", "opera", "orion", "zen",
    "dia", "chromium",
  ]

  private static let prefixNames = [
    "safari", "chrome", "firefox", "microsoft edge", "brave browser", "opera", "vivaldi",
    "chromium", "google chrome", "zen browser",
  ]

  static func windows() async throws -> [SCWindow] {
    let content = try await SCShareableContent.excludingDesktopWindows(
      true, onScreenWindowsOnly: true)
    return content.windows.filter { window in
      guard let name = window.owningApplication?.applicationName.lowercased(),
        window.windowLayer == 0, window.frame.width > 160
      else { return false }
      return exactNames.contains(name) || prefixNames.contains(where: { name.hasPrefix($0) })
    }
  }

  static func snap(_ window: SCWindow) async throws -> (Data, String) {
    let filter = SCContentFilter(desktopIndependentWindow: window)
    let config = SCStreamConfiguration()
    config.width = min(1600, Int(window.frame.width * 2))
    config.height = max(1, Int(Double(config.width) * window.frame.height / window.frame.width))
    config.showsCursor = false
    let image = try await SCScreenshotManager.captureImage(
      contentFilter: filter, configuration: config)
    return try recognize(image)
  }

  static func recognize(_ image: CGImage) throws -> (Data, String) {
    let request = VNRecognizeTextRequest()
    try VNImageRequestHandler(cgImage: image).perform([request])
    let text =
      request.results?.compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
      ?? ""
    guard
      let data = NSBitmapImageRep(cgImage: image).representation(
        using: .jpeg, properties: [.compressionFactor: 0.72])
    else { throw Problem("Could not save screenshot") }
    return (data, text)
  }
}
