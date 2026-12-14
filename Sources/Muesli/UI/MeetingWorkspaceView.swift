import SwiftUI

struct MeetingWorkspaceView: View {
  @EnvironmentObject var store: Store
  let meeting: Meeting
  let layout: LayoutMode

  @State private var confirmGufo = false
  @State private var confirmOverwrite = false

  private var isRecordingThisMeeting: Bool {
    store.active == meeting.id
  }

  private func field(_ path: WritableKeyPath<Meeting, String>) -> Binding<String> {
    Binding(
      get: { store.meeting(meeting.id)?[keyPath: path] ?? "" },
      set: { value in store.edit(meeting.id) { $0[keyPath: path] = value } }
    )
  }

  var body: some View {
    VStack(alignment: .leading, spacing: layout == .compact ? 12 : 16) {
      headerSection

      if isRecordingThisMeeting && store.phase.isRecording && !layout.showsSideBySideRecording {
        recordingControlsRow
      }

      Divider()

      contentArea
    }
    .padding(.horizontal, layout.horizontalPadding)
    .padding(.top, layout == .compact ? 14 : 22)
    .padding(.bottom, layout == .compact ? 14 : 20)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .alert("Send meeting text to Gufo Batch?", isPresented: $confirmGufo) {
      Button("Submit") { Task { await store.batch(meeting) } }
      Button("Cancel", role: .cancel) {}
    } message: {
      Text("Includes notes, transcript and OCR. Gufo retains job files for seven days.")
    }
    .alert("Replace the current summary?", isPresented: $confirmOverwrite) {
      Button("Generate") { Task { await store.summarize(meeting.id) } }
      Button("Cancel", role: .cancel) {}
    }
  }

  private var headerSection: some View {
    VStack(alignment: .leading, spacing: 8) {
      TextField("Meeting title", text: field(\.title), axis: .vertical)
        .textFieldStyle(.plain)
        .font(.system(size: layout.titleFontSize, weight: .medium, design: .serif))
        .lineLimit(1...2)

      HStack(spacing: 8) {
        HStack(spacing: 6) {
          Text(
            meeting.date.formatted(
              date: layout == .compact ? .abbreviated : .long,
              time: .shortened
            )
          )
          .lineLimit(1)
          Text("·")
          Text(meeting.state)
            .lineLimit(1)
          if meeting.synced {
            Label(
              layout == .compact ? "Synced" : (meeting.shareImages ? "Text + images" : "Text only"),
              systemImage: "icloud"
            )
            .lineLimit(1)
          }
        }
        .font(layout == .compact ? .caption : .subheadline)
        .foregroundStyle(.secondary)

        Spacer(minLength: 8)

        if isRecordingThisMeeting && store.phase.isRecording && layout.showsSideBySideRecording {
          SnapshotControlsView(compact: false)
        } else if store.active == nil && meeting.lines.isEmpty && !store.importing {
          Button {
            Task { await store.start(meeting.id) }
          } label: {
            Label(
              layout == .compact ? "Record" : "Start recording",
              systemImage: "record.circle"
            )
          }
          .buttonStyle(.borderedProminent)
          .controlSize(layout == .compact ? .regular : .large)
        }
      }

      if meeting.lines.isEmpty && store.active == nil {
        Text(
          "Captures your microphone and system audio locally. Get consent first. Browser snapshots stay off unless enabled."
        )
        .font(.caption)
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
      }
    }
  }

  @ViewBuilder
  private var recordingControlsRow: some View {
    if layout.showsSideBySideRecording {
      HStack {
        SnapshotControlsView(compact: false)
        Spacer()
      }
    } else {
      HStack(spacing: 8) {
        RecordingPaneBar(selection: $store.recordingPane, lineCount: meeting.lines.count)
        SnapshotControlsView(compact: true)
      }
    }
  }

  @ViewBuilder
  private var contentArea: some View {
    if isRecordingThisMeeting {
      if layout.showsSideBySideRecording {
        HSplitView {
          NoteEditorView(text: field(\.notes), placeholder: "Write notes…")
            .frame(minWidth: 240)
            .padding(.trailing, 10)
          TranscriptTimelineView(meeting: meeting)
            .frame(minWidth: 280)
            .padding(.leading, 14)
        }
      } else if store.recordingPane == .notes {
        NoteEditorView(
          text: field(\.notes),
          placeholder: "Write notes…",
          fontSize: layout == .compact ? 15 : 15.5
        )
      } else {
        TranscriptTimelineView(meeting: meeting, showLiveHeader: true)
      }
    } else {
      MeetingTabBar(
        selection: $store.tab,
        lineCount: meeting.lines.count,
        snapshotCount: meeting.snapshotCount,
        compact: layout == .compact
      )

      switch store.tab {
      case .notes:
        NoteEditorView(
          text: field(\.notes),
          placeholder: "Write down what matters…",
          fontSize: layout == .compact ? 15 : 15.5
        )
      case .summary:
        SummarySectionView(
          meeting: meeting,
          compact: layout == .compact,
          summaryText: field(\.summary),
          confirmGufo: $confirmGufo,
          confirmOverwrite: $confirmOverwrite
        )
      case .transcript:
        TranscriptTimelineView(meeting: meeting, onlyImages: false, showLiveHeader: false)
      case .snapshots:
        TranscriptTimelineView(meeting: meeting, onlyImages: true, showLiveHeader: false)
      }
    }
  }
}
