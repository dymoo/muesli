import AppKit
import SwiftUI
import XCTest

@testable import Muesli

private final class EmptyCalendar: CalendarSource {
  func upcoming() async throws -> [Appointment] { [] }
}

final class LayoutSnapshotTests: XCTestCase {
  @MainActor private func makeSyntheticStore(
    recording: Bool,
    recordingPane: RecordingPane = .notes,
    compactLibrary: Bool = false,
    tab: MeetingTab = .notes
  ) -> Store {
    let baseDate = Date(timeIntervalSince1970: 1_796_896_800)  // Synthetic Dec 2026 date
    var atlas = Meeting(
      id: "synthetic-atlas",
      title: "Atlas launch review",
      date: baseDate,
      notes: """
        Launch plan

        • Open the beta on Monday
        • Invite 50 teams in the first wave
        • Keep current pricing through January

        Follow-ups

        Maya — send the invitation draft today.
        Leo — check the signup funnel on Friday.

        Open question

        Should we offer a second onboarding session for North America?
        """,
      summary: """
        Key takeaways
        • Beta opens Monday for the first 50 waitlist teams.
        • Current pricing remains unchanged through January.

        Actions
        • Maya: send the invitation draft today.
        • Leo: verify signup funnel events on Friday.
        """,
      lines: [
        Line(
          seconds: 482, speaker: "Remote 1",
          text: "We've got fifty teams on the waitlist. Can we give them access on Monday?",
          sequence: 1),
        Line(
          seconds: 494, speaker: "Remote 2",
          text:
            "Yes. I'll run through signup on Friday and check that all the events are coming through.",
          sequence: 2),
        Line(
          seconds: 509, speaker: "Mic 1",
          text:
            "Let's keep the current pricing through January. That gives us a full month of feedback.",
          sequence: 3),
        Line(
          seconds: 523, speaker: "Remote 1",
          text:
            "I'll send the invitation draft this afternoon. We should include a link to the onboarding session.",
          sequence: 4),
        Line(
          seconds: 537, speaker: "Remote 2",
          text: "Could we do a second session for the teams in North America?", sequence: 5),
      ],
      names: ["Remote 1": "Maya", "Remote 2": "Leo", "Mic 1": "Alex"],
      state: recording ? MeetingState.recording.rawValue : MeetingState.complete.rawValue,
      synced: false
    )
    if !recording {
      atlas.synced = true
    }

    let otherMeetings: [Meeting] = [
      Meeting(
        id: "syn-2", title: "Weekly design critique", date: baseDate.addingTimeInterval(-86_400),
        state: MeetingState.complete.rawValue),
      Meeting(
        id: "syn-3", title: "Research debrief", date: baseDate.addingTimeInterval(-172_800),
        state: MeetingState.complete.rawValue),
      Meeting(
        id: "syn-4", title: "Roadmap planning", date: baseDate.addingTimeInterval(-259_200),
        state: MeetingState.complete.rawValue),
      Meeting(
        id: "syn-5", title: "Engineering stand-up", date: baseDate.addingTimeInterval(-345_600),
        state: MeetingState.complete.rawValue),
    ]

    let repo = InMemoryLibraryRepository(library: Library(meetings: [atlas] + otherMeetings))
    let store = Store(repository: repo, calendar: EmptyCalendar())
    store.selected = atlas.id
    store.events = [
      Appointment(
        id: "evt-1", title: "Product team sync", start: baseDate.addingTimeInterval(7_200)),
      Appointment(id: "evt-2", title: "Atlas demo", start: baseDate.addingTimeInterval(18_000)),
    ]
    if recording {
      store.edit(atlas.id) { $0.typedState = .recording }
      store.active = atlas.id
      store.phase = .recording
      store.starting = Date().addingTimeInterval(-544)
      store.recordingPane = recordingPane
    } else {
      store.tab = tab
    }
    store.showingCompactLibrary = compactLibrary
    return store
  }

  @MainActor private func renderView(
    store: Store,
    width: CGFloat,
    height: CGFloat,
    outputPath: URL?
  ) throws -> CGSize {
    let dictation = Dictation(
      defaults: UserDefaults(suiteName: "muesli.snapshot.tests")!, observeSystemEvents: false)
    let rootView = MainWindowView()
      .environmentObject(store)
      .environmentObject(dictation)
      .tint(.pine)
      .frame(width: width, height: height)
      .background(Color(nsColor: .windowBackgroundColor))

    let hosting = NSHostingView(rootView: rootView)
    hosting.appearance = NSAppearance(named: .aqua)
    hosting.frame = NSRect(x: 0, y: 0, width: width, height: height)

    let window = NSWindow(
      contentRect: NSRect(x: -4000, y: -4000, width: width, height: height),
      styleMask: [.titled, .closable, .resizable],
      backing: .buffered,
      defer: false
    )
    window.appearance = NSAppearance(named: .aqua)
    window.contentView = hosting
    window.displayIfNeeded()
    hosting.layoutSubtreeIfNeeded()
    RunLoop.main.run(until: Date().addingTimeInterval(0.08))
    hosting.layoutSubtreeIfNeeded()

    let bounds = hosting.bounds
    guard let rep = hosting.bitmapImageRepForCachingDisplay(in: bounds) else {
      throw Problem("Could not allocate bitmap image rep")
    }
    hosting.cacheDisplay(in: bounds, to: rep)

    if let outputPath {
      guard let png = rep.representation(using: .png, properties: [:]) else {
        throw Problem("Could not encode PNG")
      }
      try FileManager.default.createDirectory(
        at: outputPath.deletingLastPathComponent(), withIntermediateDirectories: true)
      try png.write(to: outputPath, options: .atomic)
    }

    window.orderOut(nil)
    return bounds.size
  }

  @MainActor func testAdaptiveLayoutsAt480And576AndFullWidth() throws {
    let snapshotDir = ProcessInfo.processInfo.environment["MUESLI_RENDER_SNAPSHOTS_DIR"]
      .map { URL(filePath: $0, directoryHint: .isDirectory) }

    let scenarios: [(String, Store, CGFloat, CGFloat)] = [
      (
        "macos-480-recording-notes.png", makeSyntheticStore(recording: true, recordingPane: .notes),
        480, 760
      ),
      (
        "macos-480-recording-transcript.png",
        makeSyntheticStore(recording: true, recordingPane: .transcript), 480, 760
      ),
      (
        "macos-480-library-while-recording.png",
        makeSyntheticStore(recording: true, compactLibrary: true), 480, 760
      ),
      (
        "macos-480-complete-tabs.png", makeSyntheticStore(recording: false, tab: .summary), 480, 760
      ),
      (
        "macos-576-recording-notes.png", makeSyntheticStore(recording: true, recordingPane: .notes),
        576, 760
      ),
      ("macos-1180-full-width.png", makeSyntheticStore(recording: true), 1180, 780),
    ]

    for (filename, store, width, height) in scenarios {
      let rendered = try renderView(
        store: store,
        width: width,
        height: height,
        outputPath: snapshotDir?.appending(path: filename)
      )
      XCTAssertEqual(rendered.width, width, accuracy: 1.0)
      XCTAssertEqual(rendered.height, height, accuracy: 1.0)
    }
  }
}
