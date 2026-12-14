import Foundation
import ScreenCaptureKit
import SwiftUI

@MainActor final class Store: ObservableObject {
  @Published var library = Library()
  @Published var selected: String?
  @Published var active: String?
  @Published var phase: RecordingPhase = .idle
  @Published var error = ""
  @Published var cloudStatus = ""
  @Published var events: [Appointment] = []
  @Published var windows: [SCWindow] = []
  @Published var window: SCWindow?
  @Published var auto = false
  @Published var focusLine: UUID?
  @Published var processing = Set<String>()
  @Published var pendingImports: [ImportRequest] = []
  @Published var memories: [Evidence] = []
  @Published var results: [Evidence] = []
  @Published var answer = ""
  @Published var question = ""
  @Published var busy = false
  @Published var tab: MeetingTab = .notes
  @Published var recordingPane: RecordingPane = .notes
  @Published var activeSheet: SheetRoute?
  @Published var showingCompactLibrary = false
  @Published var importing = false
  @Published var starting = Date()
  @Published var submitting = false

  private let repository: LibraryStorePersistence
  private let calendar: CalendarSource
  private let captureFactory: () -> AudioCaptureSession
  private let summarizer: (String) async throws -> String
  private var capture: AudioCaptureSession?
  private var snapping = false
  private var lastShot = Date.distantPast
  private var writable = true
  private var backgroundTasks: [Task<Void, Never>] = []

  var current: Meeting? {
    library.meetings.first { $0.id == selected }
  }

  func meeting(_ id: String) -> Meeting? {
    library.meetings.first { $0.id == id }
  }

  func snapshotURL(for filename: String) -> URL {
    repository.snapshotURL(named: filename)
  }

  init(
    repository: LibraryStorePersistence = FileLibraryRepository(),
    calendar: CalendarSource = AppleCalendar(),
    captureFactory: @escaping () -> AudioCaptureSession = { Capture() },
    summarizer: @escaping (String) async throws -> String = { try await Intelligence.summarize($0) }
  ) {
    self.repository = repository
    self.calendar = calendar
    self.captureFactory = captureFactory
    self.summarizer = summarizer
    loadInitialLibrary()
  }

  deinit {
    backgroundTasks.forEach { $0.cancel() }
  }

  private func loadInitialLibrary() {
    do {
      try repository.prepareDirectories()
      if let loaded = try repository.loadLibrary() {
        library = loaded
        selected = library.meetings.first?.id
        for var meeting in library.meetings where meeting.typedState.isInProgressOnDisk {
          meeting.typedState = .interrupted
          save(meeting)
        }
      }
      pendingImports = repository.loadInboxRequests()
    } catch {
      writable = false
      self.error = "Library unavailable. Original preserved. " + error.localizedDescription
    }
  }

  func startBackgroundTasks() {
    guard backgroundTasks.isEmpty else { return }
    backgroundTasks = [
      Task { [weak self] in await self?.syncLoop() },
      Task { [weak self] in await self?.tickLoop() },
      Task { [weak self] in await self?.pollLoop() },
    ]
  }

  func stopBackgroundTasks() {
    backgroundTasks.forEach { $0.cancel() }
    backgroundTasks.removeAll()
  }

  func persist() {
    guard writable else { return }
    do {
      try repository.saveLibrary(library)
    } catch {
      self.error = "Could not save library. " + error.localizedDescription
    }
  }

  func save(_ meeting: Meeting) {
    library.update(meeting)
    persist()
  }

  func create(_ title: String = "Untitled meeting") {
    let meeting = Meeting(title: title)
    save(meeting)
    open(meeting.id)
  }

  func open(_ id: String) {
    selected = id
    tab = .notes
    focusLine = nil
    showingCompactLibrary = false
  }

  func edit(_ id: String, _ update: (inout Meeting) -> Void) {
    if var meeting = meeting(id) {
      update(&meeting)
      save(meeting)
    }
  }

  func delete(_ meeting: Meeting) {
    guard meeting.id != active else { return }
    library.delete(meeting)
    persist()
    for line in meeting.lines {
      if let image = line.image {
        repository.removeSnapshot(named: image)
      }
    }
    results = []
    answer = ""
    memories = []
    selected = library.meetings.first?.id
    if selected == nil {
      showingCompactLibrary = true
    }
  }

  func refreshCalendar() async {
    do {
      events = try await calendar.upcoming()
    } catch {
      self.error = error.localizedDescription
    }
  }

  func refreshWindows() async {
    do {
      windows = try await Browser.windows()
      if windows.isEmpty {
        error = "No visible browser windows found."
      }
    } catch {
      self.error = error.localizedDescription
    }
  }

  func start(_ id: String) async {
    guard active == nil, !importing, writable else { return }
    active = id
    phase = .preparing
    recordingPane = .notes
    showingCompactLibrary = false
    let session = captureFactory()
    capture = session
    session.failure = { [weak self] issue in
      Task { @MainActor in
        guard let self, self.active == id else { return }
        self.error = issue.localizedDescription
        if self.phase.isRecording {
          await self.stop()
        }
      }
    }
    do {
      try await session.start { [weak self] lines in self?.append(lines, to: id) }
      starting = Date()
      phase = .recording
      edit(id) { $0.typedState = .recording }
    } catch {
      await session.stop()
      active = nil
      capture = nil
      phase = .idle
      self.error = error.localizedDescription
    }
  }

  func append(_ lines: [Line], to id: String) {
    guard !lines.isEmpty else { return }
    edit(id) { meeting in
      let start = meeting.lines.count
      for (offset, var line) in lines.enumerated() {
        line.sequence = start + offset + 1
        meeting.lines.append(line)
      }
      meeting.lines.sort { $0.seconds < $1.seconds }
    }
  }

  func stop() async {
    guard let id = active, phase.isRecording else { return }
    phase = .finishing
    auto = false
    window = nil
    edit(id) { $0.typedState = .finishing }
    await capture?.stop()
    capture = nil
    active = nil
    phase = .idle
    edit(id) { $0.typedState = .complete }
    if meeting(id)?.summary.isEmpty == true {
      await summarize(id)
    }
  }

  func snap() async {
    guard let id = active, phase.isRecording, let target = window, !snapping else { return }
    snapping = true
    lastShot = Date()
    defer { snapping = false }
    let elapsed = Date().timeIntervalSince(starting)
    do {
      let (data, ocr) = try await Browser.snap(target)
      guard active == id, window?.windowID == target.windowID, phase.isRecording else { return }
      let filename = UUID().uuidString + ".jpg"
      try repository.saveSnapshot(data, named: filename)
      append(
        [
          Line(
            seconds: elapsed, speaker: "Browser", text: String(ocr.prefix(18000)), image: filename)
        ],
        to: id
      )
    } catch {
      auto = false
      self.error = error.localizedDescription
    }
  }

  func summarize(_ id: String) async {
    guard let meeting = meeting(id), !processing.contains(id),
      !meeting.notes.isEmpty || !meeting.lines.isEmpty
    else { return }
    processing.insert(id)
    defer { processing.remove(id) }
    do {
      let text = try await summarizer(meeting.content)
      if self.meeting(id)?.summary == meeting.summary {
        edit(id) { $0.summary = text }
      } else {
        error = "Summary changed during generation. Kept your edit."
      }
    } catch {
      self.error = error.localizedDescription
    }
  }

  func syncLoop() async {
    var delay = 1
    while !Task.isCancelled {
      if let change = library.pending.first, !library.endpoint.isEmpty {
        do {
          try await Cloud.send(
            change,
            to: library.endpoint,
            snapshotURL: { [repository] name in repository.snapshotURL(named: name) }
          )
          library.pending.removeAll { $0.id == change.id }
          persist()
          cloudStatus = "Synced"
          delay = 1
          continue
        } catch {
          cloudStatus = error.localizedDescription
          delay = min(60, delay * 2)
        }
      }
      try? await Task.sleep(for: .seconds(delay))
    }
  }

  func tickLoop() async {
    while !Task.isCancelled {
      if auto, Date().timeIntervalSince(lastShot) > 20 {
        await snap()
      }
      if library.endpoint.isEmpty, !library.meetings.isEmpty,
        Date().timeIntervalSince(library.memory?.generated ?? .distantPast) > 86400
      {
        await memory("dream")
      }
      pendingImports = repository.loadInboxRequests()
      try? await Task.sleep(for: .seconds(2))
    }
  }

  func dismiss(_ item: ImportRequest) {
    repository.removeInboxRequest(id: item.id)
    pendingImports.removeAll { $0.id == item.id }
  }

  func accept(_ item: ImportRequest) async {
    guard !importing, active == nil else { return }
    if let source = item.source,
      let existing = library.meetings.first(where: { $0.source == source })
    {
      open(existing.id)
      dismiss(item)
      return
    }
    importing = true
    defer { importing = false }
    var meeting = Meeting(title: item.title)
    meeting.source = item.source
    meeting.typedState = .importing
    save(meeting)
    open(meeting.id)
    let id = meeting.id
    do {
      if let text = item.transcript {
        let lines = Transcript.parse(text)
        append(lines, to: id)
      } else if let path = item.path {
        try await AudioImport.run(URL(filePath: path)) { [weak self] lines in
          self?.append(lines, to: id)
        }
      }
      edit(id) { $0.typedState = .complete }
      dismiss(item)
      await summarize(id)
    } catch {
      edit(id) {
        $0.typedState = .importFailed
        $0.source = nil
      }
      self.error = error.localizedDescription
    }
  }

  func ask() async {
    guard !question.isEmpty, !busy else { return }
    busy = true
    defer { busy = false }
    let query = question
    results = []
    answer = ""
    do {
      if !library.endpoint.isEmpty {
        do {
          let data = try await Cloud.post(
            library.endpoint, "search", ["body": query, "vector": try Cloud.embedding(query)])
          results = try JSONDecoder().decode([Evidence].self, from: data)
        } catch {
          self.error = "Worker unavailable. Using local search."
        }
      }
      let local = library.meetings.flatMap { meeting in
        meeting.pieces.filter { $0.id != "state" }.map {
          Evidence(meeting: meeting.id, id: $0.id, body: $0.body)
        }
      }
      let hits = await Task.detached(priority: .userInitiated) {
        Retrieval.rank(query, documents: local.map(\.body), limit: 6)
      }.value
      let ranked = hits.map { hit in
        var source = local[hit.index]
        source.body = hit.excerpt
        return source
      }
      var seen = Set<String>()
      let candidates = (0..<6).flatMap { index in
        [
          ranked.indices.contains(index) ? ranked[index] : nil,
          results.indices.contains(index) ? results[index] : nil,
        ].compactMap { $0 }
      }
      results = Array(candidates.filter { seen.insert($0.identity).inserted }.prefix(6))
      guard !results.isEmpty else {
        answer = "No matching evidence found."
        return
      }
      let context = results.enumerated()
        .map { "[\($0.offset + 1)] \($0.element.body.prefix(700))" }
        .joined(separator: "\n")
      answer = try await Intelligence.generate(
        "Answer only from the supplied excerpts. Cite each claim using [1], [2] and so on. If unsupported, say so.",
        query + "\n" + context
      )
    } catch {
      self.error = error.localizedDescription
    }
  }

  func memory(_ path: String = "memory", topic: String = "") async {
    if library.endpoint.isEmpty {
      var local = library.memory ?? LocalMemory()
      if path == "forget" { local.hidden.insert(topic) }
      if path != "memory" || local.topics.isEmpty {
        local.rebuild(library.meetings)
        library.memory = local
        persist()
      }
      memories = local.evidence(library.meetings)
      return
    }
    do {
      if path != "memory" {
        _ = try await Cloud.post(library.endpoint, path, ["topic": topic])
      }
      memories = try JSONDecoder().decode(
        [Evidence].self, from: try await Cloud.post(library.endpoint, "memory", [:]))
    } catch {
      self.error = error.localizedDescription
    }
  }

  func batch(_ meeting: Meeting) async {
    guard !submitting, !library.meetings.contains(where: { $0.batch?.active == true }) else {
      error = "A Gufo batch is already running."
      return
    }
    submitting = true
    defer { submitting = false }
    do {
      let job = try await Gufo.submit(meeting)
      edit(meeting.id) { $0.batch = job }
    } catch {
      self.error = error.localizedDescription
    }
  }

  func pollLoop() async {
    while !Task.isCancelled {
      if let meeting = library.meetings.first(where: { $0.batch?.active == true }),
        var batch = meeting.batch,
        batch.next <= Date()
      {
        do {
          let updated = try await Gufo.poll(batch, meeting: meeting.id)
          edit(meeting.id) {
            $0.batch = updated
            if let output = updated.output, $0.summary == batch.original {
              $0.summary = output
            }
          }
        } catch {
          batch.attempts += 1
          batch.next = Date().addingTimeInterval(Double.random(in: 60...300))
          if batch.attempts >= 8 { batch.status = "Check coordinator" }
          edit(meeting.id) { $0.batch = batch }
          self.error = error.localizedDescription
        }
      }
      try? await Task.sleep(for: .seconds(15))
    }
  }

  func jumpToEvidence(_ evidence: Evidence) {
    open(evidence.meeting)
    focusLine = UUID(uuidString: evidence.id.replacingOccurrences(of: "shot-", with: ""))
    if evidence.id == "summary" {
      tab = .summary
    } else if evidence.id == "notes" {
      tab = .notes
    } else {
      tab = .transcript
    }
  }

  func copyNotes(for meeting: Meeting) {
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(meeting.content + "\n" + meeting.summary, forType: .string)
  }

  func filterMeetings(matching query: String) -> [Meeting] {
    guard !query.isEmpty else { return library.meetings }
    return library.meetings.filter {
      ($0.content + $0.summary).localizedCaseInsensitiveContains(query)
    }
  }

  var syncStatusText: String {
    if library.pending.isEmpty {
      return library.endpoint.isEmpty ? "On this Mac" : "Sync ready"
    }
    return "\(library.pending.count) pending · \(cloudStatus)"
  }
}
