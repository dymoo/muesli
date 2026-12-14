import AppKit
import Foundation

@MainActor final class LocalWeb: ObservableObject {
  @Published private(set) var running = false
  private var child: Process?
  private var stdinPipe: Pipe?
  private var stdoutPipe: Pipe?

  deinit {
    stdoutPipe?.fileHandleForReading.readabilityHandler = nil
    child?.terminate()
  }

  func toggle() throws {
    if running {
      stop()
    } else {
      try start()
    }
  }

  func stop() {
    stdoutPipe?.fileHandleForReading.readabilityHandler = nil
    stdoutPipe = nil
    stdinPipe = nil
    child?.terminate()
    child = nil
    running = false
  }

  func start() throws {
    guard !running else { return }
    guard let script = Bundle.main.resourceURL?.appending(path: "bridge/web.mjs"),
      FileManager.default.fileExists(atPath: script.path),
      let executable = ["/opt/homebrew/bin/node", "/usr/local/bin/node"].first(where: {
        FileManager.default.isExecutableFile(atPath: $0)
      })
    else { throw Problem("Install Node 24+ and build the app bundle to use the local web view.") }

    let process = Process()
    let input = Pipe()
    let output = Pipe()
    process.executableURL = URL(filePath: executable)
    process.arguments = [script.path, "--app"]
    process.standardInput = input
    process.standardOutput = output
    process.terminationHandler = { [weak self] terminated in
      Task { @MainActor in
        if self?.child === terminated {
          self?.stdoutPipe?.fileHandleForReading.readabilityHandler = nil
          self?.stdoutPipe = nil
          self?.stdinPipe = nil
          self?.child = nil
          self?.running = false
        }
      }
    }
    output.fileHandleForReading.readabilityHandler = { handle in
      let data = handle.availableData
      guard !data.isEmpty else {
        handle.readabilityHandler = nil
        return
      }
      if let text = String(data: data, encoding: .utf8), text.hasPrefix("http://127.0.0.1:"),
        let url = URL(string: text.trimmingCharacters(in: .whitespacesAndNewlines))
      {
        DispatchQueue.main.async { NSWorkspace.shared.open(url) }
      }
    }
    try process.run()
    stdinPipe = input
    stdoutPipe = output
    child = process
    running = true
  }
}
