import Foundation

struct Problem: LocalizedError, Equatable {
  let errorDescription: String?

  init(_ message: String) {
    self.errorDescription = message
  }
}

func clock(_ seconds: Double) -> String {
  let total = max(0, Int(seconds))
  return String(format: "%02d:%02d:%02d", total / 3600, (total / 60) % 60, total % 60)
}

enum MeetingState: String, Codable, Equatable, Hashable, Sendable {
  case ready = "Ready"
  case recording = "Recording"
  case finishing = "Finishing"
  case complete = "Complete"
  case interrupted = "Interrupted"
  case importing = "Importing"
  case importFailed = "Import failed"

  var isInProgressOnDisk: Bool {
    switch self {
    case .recording, .finishing, .importing:
      return true
    case .ready, .complete, .interrupted, .importFailed:
      return false
    }
  }
}

struct Line: Codable, Identifiable, Equatable, Sendable {
  var id = UUID()
  var seconds: Double
  var speaker: String
  var text: String
  var image: String?
  var sequence: Int?
}

struct Piece: Codable, Equatable, Sendable {
  let id: String
  let body: String
  var image: String?
}

struct Change: Codable, Identifiable, Equatable, Sendable {
  let meeting: String
  let revision: Int
  let piece: Piece?

  var id: Int { revision }
}

struct Batch: Codable, Equatable, Sendable {
  var id: String
  var status: String
  var original: String
  var output: String?
  var next = Date()
  var attempts = 0

  var active: Bool {
    ["validating", "in_progress", "finalizing", "queued", "cancelling"].contains(status)
  }
}

struct Evidence: Codable, Identifiable, Equatable, Sendable {
  var meeting: String
  var id: String
  var body: String
  var topic: String?
  var generated: Int?

  var identity: String { meeting + "-" + id }
}

struct ImportRequest: Codable, Identifiable, Equatable, Sendable {
  var id: String
  var title: String
  var path: String?
  var transcript: String?
  var source: String?
}

struct Appointment: Identifiable, Equatable, Sendable {
  let id: String
  let title: String
  let start: Date
}

struct Meeting: Identifiable, Codable, Equatable, Sendable {
  var id = UUID().uuidString
  var title = "Untitled meeting"
  var date = Date()
  var notes = ""
  var summary = ""
  var lines: [Line] = []
  var names: [String: String] = [:]
  var state: String = MeetingState.ready.rawValue
  var synced = false
  var shareImages = false
  var source: String?
  var batch: Batch?

  var typedState: MeetingState {
    get { MeetingState(rawValue: state) ?? .ready }
    set { state = newValue.rawValue }
  }

  var snapshotCount: Int {
    lines.reduce(0) { count, line in count + (line.image != nil ? 1 : 0) }
  }

  func label(_ line: Line) -> String {
    names[line.speaker] ?? line.speaker
  }

  func key(_ line: Line) -> String {
    (line.image != nil && shareImages ? "shot-" : "") + line.id.uuidString
  }

  func body(_ line: Line) -> String {
    "\(clock(line.seconds))  \(label(line))\n\(line.text)"
  }

  var content: String {
    ([title, notes] + lines.map(body)).joined(separator: "\n")
  }

  var pieces: [Piece] {
    var result = [
      Piece(id: "title", body: title),
      Piece(id: "notes", body: notes),
      Piece(id: "summary", body: summary),
      Piece(id: "state", body: state),
    ]
    result += lines.map { Piece(id: key($0), body: body($0), image: shareImages ? $0.image : nil) }
    return result
  }
}

struct Library: Codable, Equatable, Sendable {
  var meetings: [Meeting] = []
  var pending: [Change] = []
  var sequence = 0
  var endpoint = ""
  var memory: LocalMemory?

  mutating func update(_ meeting: Meeting) {
    let old = meetings.first { $0.id == meeting.id }
    if let index = meetings.firstIndex(where: { $0.id == meeting.id }) {
      meetings[index] = meeting
    } else {
      meetings.insert(meeting, at: 0)
    }

    guard meeting.synced else { return }

    let before = Dictionary(
      uniqueKeysWithValues: (old?.synced == true ? old?.pieces ?? [] : []).map { ($0.id, $0) }
    )
    for piece in meeting.pieces where before[piece.id] != piece {
      sequence += 1
      pending.removeAll { $0.meeting == meeting.id && $0.piece?.id == piece.id }
      pending.append(Change(meeting: meeting.id, revision: sequence, piece: piece))
    }
  }

  mutating func delete(_ meeting: Meeting) {
    meetings.removeAll { $0.id == meeting.id }
    memory?.rebuild(meetings)
    pending.removeAll { $0.meeting == meeting.id }
    if meeting.synced {
      sequence += 1
      pending.insert(Change(meeting: meeting.id, revision: sequence, piece: nil), at: 0)
    }
  }
}
