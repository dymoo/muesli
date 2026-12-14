import XCTest

@testable import Muesli

private final class StubCalendar: CalendarSource {
  var items: [Appointment]
  init(_ items: [Appointment] = []) { self.items = items }
  func upcoming() async throws -> [Appointment] { items }
}

private final class StubCaptureSession: AudioCaptureSession {
  var failure: ((Error) -> Void)?
  private var emitHandler: (@MainActor ([Line]) -> Void)?
  var started = false
  var stopped = false

  func start(emit: @escaping @MainActor ([Line]) -> Void) async throws {
    started = true
    emitHandler = emit
  }

  func stop() async {
    stopped = true
  }

  @MainActor func emit(_ lines: [Line]) {
    emitHandler?(lines)
  }
}

final class StoreAndLayoutTests: XCTestCase {
  func testLayoutModeBreakpointsCoverThirdScreenAndFullWidth() {
    XCTAssertEqual(LayoutMode.forWidth(480), .compact)
    XCTAssertEqual(LayoutMode.forWidth(576), .compact)
    XCTAssertEqual(LayoutMode.forWidth(679), .compact)
    XCTAssertEqual(LayoutMode.forWidth(680), .medium)
    XCTAssertEqual(LayoutMode.forWidth(879), .medium)
    XCTAssertEqual(LayoutMode.forWidth(880), .wide)
    XCTAssertEqual(LayoutMode.forWidth(1180), .wide)

    XCTAssertTrue(LayoutMode.compact.usesSingleColumnNavigation)
    XCTAssertFalse(LayoutMode.compact.showsSideBySideRecording)
    XCTAssertFalse(LayoutMode.medium.usesSingleColumnNavigation)
    XCTAssertFalse(LayoutMode.medium.showsSideBySideRecording)
    XCTAssertTrue(LayoutMode.wide.showsSideBySideRecording)

    XCTAssertEqual(
      MeetingTab.snapshots.title(lineCount: 4, snapshotCount: 2, compact: true), "Shots (2)")
    XCTAssertEqual(
      MeetingTab.snapshots.title(lineCount: 4, snapshotCount: 2, compact: false), "Snapshots · 2")
    XCTAssertEqual(RecordingPane.transcript.label(lineCount: 5), "Transcript (5)")
  }

  @MainActor func testStoreRecoversInterruptedMeetingsAndRunsRecordingLifecycle() async {
    var interrupted = Meeting(title: "Previous call")
    interrupted.typedState = .recording
    let repo = InMemoryLibraryRepository(library: Library(meetings: [interrupted]))
    let capture = StubCaptureSession()
    let store = Store(
      repository: repo,
      calendar: StubCalendar([
        Appointment(id: "evt-1", title: "Atlas demo", start: Date().addingTimeInterval(3600))
      ]),
      captureFactory: { capture },
      summarizer: { _ in "Synthetic summary: launch approved." }
    )

    XCTAssertEqual(store.library.meetings.first?.typedState, .interrupted)

    await store.refreshCalendar()
    XCTAssertEqual(store.events.count, 1)

    store.create("Atlas launch review")
    guard let id = store.selected else {
      XCTFail("Expected newly created meeting to be selected")
      return
    }
    XCTAssertFalse(store.showingCompactLibrary)

    await store.start(id)
    XCTAssertTrue(capture.started)
    XCTAssertEqual(store.active, id)
    XCTAssertEqual(store.phase, .recording)
    XCTAssertEqual(store.meeting(id)?.typedState, .recording)

    capture.emit([Line(seconds: 12, speaker: "Remote 1", text: "Open beta on Monday.")])
    XCTAssertEqual(store.meeting(id)?.lines.count, 1)

    await store.stop()
    XCTAssertTrue(capture.stopped)
    XCTAssertNil(store.active)
    XCTAssertEqual(store.phase, .idle)
    XCTAssertEqual(store.meeting(id)?.typedState, .complete)
    XCTAssertEqual(store.meeting(id)?.summary, "Synthetic summary: launch approved.")
  }

  @MainActor func testStoreAcceptsAndDeduplicatesInboxTranscriptsAndHandlesDelete() async {
    let request = ImportRequest(
      id: "req-1",
      title: "Design critique",
      transcript: "[00:05] Maya: Ship the compact layout.",
      source: "granola:synthetic-1"
    )
    let repo = InMemoryLibraryRepository(inbox: [request])
    let store = Store(
      repository: repo,
      calendar: StubCalendar(),
      summarizer: { _ in "Compact layout approved." }
    )

    XCTAssertEqual(store.pendingImports.count, 1)
    await store.accept(request)
    XCTAssertEqual(store.library.meetings.count, 1)
    XCTAssertEqual(store.pendingImports.count, 0)
    let firstID = store.library.meetings[0].id

    // Re-importing the same source opens the existing meeting without duplicating it.
    await store.accept(request)
    XCTAssertEqual(store.library.meetings.count, 1)
    XCTAssertEqual(store.selected, firstID)

    let evidence = Evidence(
      meeting: firstID,
      id: store.library.meetings[0].lines[0].id.uuidString,
      body: "Ship the compact layout."
    )
    store.jumpToEvidence(evidence)
    XCTAssertEqual(store.tab, .transcript)
    XCTAssertNotNil(store.focusLine)

    store.delete(store.library.meetings[0])
    XCTAssertTrue(store.library.meetings.isEmpty)
    XCTAssertTrue(store.showingCompactLibrary)
  }
}
