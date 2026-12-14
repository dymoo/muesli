import AVFoundation
import AppKit

private final class MicrophoneBuffer: @unchecked Sendable {
  private let lock = NSLock()
  private var samples = [Float]()
  private var failed = false

  func append(_ buffer: AVAudioPCMBuffer) {
    do {
      let values = try PCM.samples(buffer)
      lock.withLock {
        if samples.count < 16000 * 121 {
          samples += values
        }
      }
    } catch {
      lock.withLock { failed = true }
    }
  }

  func finish() throws -> [Float] {
    try lock.withLock {
      guard !failed else { throw Problem("Microphone format changed. Please try again.") }
      return samples
    }
  }
}

@MainActor final class Dictation: ObservableObject {
  @Published private(set) var enabled: Bool
  @Published private(set) var status = ""
  @Published private(set) var listening = false
  @Published private(set) var recovery = ""
  @Published private(set) var ready = false

  private let defaults: UserDefaults
  private let hud = DictationHUD()
  private var hold = HoldKey()
  private var monitors = [Any]()
  private var chordMonitors = [Any]()
  private var appObserver: NSObjectProtocol?
  private var workspaceObservers = [NSObjectProtocol]()
  private var engine: AVAudioEngine?
  private var audio: MicrophoneBuffer?
  private var focus: DictationFocus?
  private var started = Date()
  private var generation = UUID()
  private var timer: Task<Void, Never>?
  private var notice: Task<Void, Never>?
  private var preparing = false

  init(defaults: UserDefaults = .standard, observeSystemEvents: Bool = true) {
    self.defaults = defaults
    self.enabled = defaults.bool(forKey: "fnDictation")
    if observeSystemEvents {
      startObserving()
      if enabled {
        Task { await prepare(prompt: false) }
      }
    }
  }

  deinit {
    timer?.cancel()
    notice?.cancel()
    monitors.forEach(NSEvent.removeMonitor)
    chordMonitors.forEach(NSEvent.removeMonitor)
    if let appObserver {
      NotificationCenter.default.removeObserver(appObserver)
    }
    for observer in workspaceObservers {
      NSWorkspace.shared.notificationCenter.removeObserver(observer)
    }
  }

  func startObserving() {
    guard appObserver == nil else { return }
    appObserver = NotificationCenter.default.addObserver(
      forName: NSApplication.didBecomeActiveNotification,
      object: nil,
      queue: .main
    ) { [weak self] _ in
      Task { @MainActor in
        if AXIsProcessTrusted() {
          await self?.prepare(prompt: false)
        }
      }
    }
    for name in [NSWorkspace.willSleepNotification, NSWorkspace.sessionDidResignActiveNotification]
    {
      let observer = NSWorkspace.shared.notificationCenter.addObserver(
        forName: name,
        object: nil,
        queue: .main
      ) { [weak self] _ in
        Task { @MainActor in
          self?.cancel()
          self?.recovery = ""
        }
      }
      workspaceObservers.append(observer)
    }
  }

  func toggle(_ on: Bool) {
    enabled = on
    defaults.set(on, forKey: "fnDictation")
    if on {
      Task { await prepare(prompt: true) }
    } else {
      cancel()
      ready = false
      recovery = ""
      status = ""
      monitors.forEach(NSEvent.removeMonitor)
      monitors = []
    }
  }

  func prepare(prompt: Bool) async {
    guard enabled, !ready, !preparing else { return }
    preparing = true
    defer { preparing = false }
    guard AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": prompt] as CFDictionary)
    else {
      status = "Allow Muesli in Accessibility, then choose Retry."
      return
    }
    guard await AVCaptureDevice.requestAccess(for: .audio) else {
      status = "Allow microphone access, then choose Retry."
      return
    }
    do {
      guard enabled else { return }
      status = "Preparing on-device dictation…"
      try await LocalSpeech.prepare()
      guard enabled else { return }
      let types: NSEvent.EventTypeMask = [.flagsChanged]
      guard
        let global = NSEvent.addGlobalMonitorForEvents(
          matching: types,
          handler: { [weak self] event in self?.handleEvent(event) }
        )
      else { throw Problem("Keyboard monitoring unavailable.") }
      monitors.append(global)
      if let local = NSEvent.addLocalMonitorForEvents(
        matching: types,
        handler: { [weak self] event in
          self?.handleEvent(event)
          return event
        }
      ) {
        monitors.append(local)
      }
      status = ""
      ready = true
    } catch {
      status = error.localizedDescription
    }
  }

  private func handleEvent(_ event: NSEvent) {
    guard enabled, ready else { return }
    let flags = event.modifierFlags
    let chord = !flags.intersection([.command, .option, .control, .shift]).isEmpty
    switch hold.handle(
      fn: flags.contains(.function),
      isFnKey: event.type == .flagsChanged && event.keyCode == 63,
      chord: chord
    ) {
    case .start: begin()
    case .release: finish()
    case .cancel: cancel()
    case .ignore: break
    }
  }

  private func begin() {
    guard !listening, audio == nil else {
      hold.down = false
      return
    }
    guard let target = DictationFocus.current() else {
      show("Choose a non-secure text field", seconds: 2)
      return
    }
    generation = UUID()
    let engine = AVAudioEngine()
    let buffer = MicrophoneBuffer()
    let mic = engine.inputNode
    let format = mic.outputFormat(forBus: 0)
    guard format.sampleRate > 0, format.channelCount > 0 else {
      show("Microphone unavailable", seconds: 2)
      return
    }
    mic.installTap(onBus: 0, bufferSize: 1024, format: format) { input, _ in buffer.append(input) }
    do {
      try engine.start()
    } catch {
      mic.removeTap(onBus: 0)
      show("Cannot start microphone", seconds: 2)
      return
    }
    // Watch for a shortcut only during a hold. Never read the typed characters.
    if let global = NSEvent.addGlobalMonitorForEvents(
      matching: .keyDown, handler: { [weak self] _ in self?.cancel() })
    {
      chordMonitors.append(global)
    }
    if let local = NSEvent.addLocalMonitorForEvents(
      matching: .keyDown,
      handler: { [weak self] event in
        self?.cancel()
        return event
      }
    ) {
      chordMonitors.append(local)
    }
    self.engine = engine
    audio = buffer
    focus = target
    started = Date()
    listening = true
    show("Listening  ·  Release fn to type")
    timer = Task { [weak self] in
      for _ in 0..<1200 {
        try? await Task.sleep(for: .milliseconds(100))
        guard !Task.isCancelled else { return }
        if !NSEvent.modifierFlags.contains(.function) {
          self?.hold.down = false
          self?.finish()
          return
        }
      }
      self?.cancel()
      self?.show("Dictation stopped at two minutes", seconds: 3)
    }
  }

  private func stopMic() {
    chordMonitors.forEach(NSEvent.removeMonitor)
    chordMonitors = []
    timer?.cancel()
    timer = nil
    engine?.stop()
    engine?.inputNode.removeTap(onBus: 0)
    engine = nil
    listening = false
  }

  func cancel() {
    generation = UUID()
    hold.down = false
    stopMic()
    audio = nil
    focus = nil
    notice?.cancel()
    hud.hide()
    if ready { status = "" }
  }

  private func finish() {
    guard listening, let buffer = audio, let target = focus else { return }
    stopMic()
    guard Date().timeIntervalSince(started) > 0.22 else {
      cancel()
      return
    }
    let id = generation
    show("Transcribing on this Mac…")
    Task {
      defer {
        if generation == id {
          audio = nil
          focus = nil
        }
      }
      do {
        let text = try await LocalSpeech.dictate(buffer.finish())
        guard generation == id, enabled else { return }
        if text.isEmpty {
          show("No speech detected", seconds: 2)
          return
        }
        if target.insert(text) {
          show("Inserted", seconds: 1)
        } else {
          recovery = text
          show("Copy dictation from the Muesli menu", seconds: 4)
        }
      } catch {
        if generation == id {
          show("Dictation failed · Try again", seconds: 3)
        }
      }
    }
  }

  func copy() {
    guard !recovery.isEmpty else { return }
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(recovery, forType: .string)
    recovery = ""
  }

  func discard() {
    recovery = ""
  }

  private func show(_ message: String, seconds: Int? = nil) {
    notice?.cancel()
    status = message
    hud.show(message: message, listening: listening)
    if let seconds {
      notice = Task { [weak self] in
        try? await Task.sleep(for: .seconds(seconds))
        guard !Task.isCancelled else { return }
        self?.hud.hide()
        self?.status = ""
      }
    }
  }
}
