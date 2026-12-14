import CoreGraphics
import Foundation

enum LayoutMode: Equatable, Sendable {
  case compact
  case medium
  case wide

  static let compactBreakpoint: CGFloat = 680
  static let wideBreakpoint: CGFloat = 880

  static func forWidth(_ width: CGFloat) -> LayoutMode {
    if width < compactBreakpoint {
      return .compact
    }
    if width < wideBreakpoint {
      return .medium
    }
    return .wide
  }

  var usesSingleColumnNavigation: Bool {
    self == .compact
  }

  var showsSideBySideRecording: Bool {
    self == .wide
  }

  var showsExtendedRecordingMetadata: Bool {
    self != .compact
  }

  var showsFullToolbarActions: Bool {
    self == .wide
  }

  var horizontalPadding: CGFloat {
    switch self {
    case .compact: return 16
    case .medium: return 22
    case .wide: return 28
    }
  }

  var titleFontSize: CGFloat {
    switch self {
    case .compact: return 22
    case .medium: return 26
    case .wide: return 30
    }
  }
}

enum MeetingTab: Int, CaseIterable, Identifiable, Equatable, Sendable {
  case notes = 0
  case summary = 1
  case transcript = 2
  case snapshots = 3

  var id: Int { rawValue }

  func title(lineCount: Int, snapshotCount: Int, compact: Bool) -> String {
    switch self {
    case .notes:
      return "Notes"
    case .summary:
      return "Summary"
    case .transcript:
      if lineCount == 0 {
        return "Transcript"
      }
      return compact ? "Transcript (\(lineCount))" : "Transcript · \(lineCount)"
    case .snapshots:
      if snapshotCount == 0 {
        return compact ? "Shots" : "Snapshots"
      }
      return compact ? "Shots (\(snapshotCount))" : "Snapshots · \(snapshotCount)"
    }
  }
}

enum RecordingPane: String, CaseIterable, Identifiable, Equatable, Sendable {
  case notes
  case transcript

  var id: String { rawValue }

  func label(lineCount: Int) -> String {
    switch self {
    case .notes:
      return "Notes"
    case .transcript:
      return lineCount > 0 ? "Transcript (\(lineCount))" : "Transcript"
    }
  }
}

enum RecordingPhase: Equatable, Sendable {
  case idle
  case preparing
  case recording
  case finishing

  var displayLabel: String {
    switch self {
    case .idle: return ""
    case .preparing: return "Preparing audio…"
    case .recording: return "Recording"
    case .finishing: return "Finishing"
    }
  }

  var isActive: Bool {
    self != .idle
  }

  var isRecording: Bool {
    self == .recording
  }
}

enum SheetRoute: String, Identifiable, Equatable, Sendable {
  case settings
  case sync
  case ask
  case memory
  case inbox

  var id: String { rawValue }

  var title: String {
    switch self {
    case .settings: return "Settings"
    case .sync: return "Sync"
    case .ask: return "Ask"
    case .memory: return "Memory"
    case .inbox: return "MCP inbox"
    }
  }
}
