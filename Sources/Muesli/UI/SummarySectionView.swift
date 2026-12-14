import SwiftUI

struct SummarySectionView: View {
  @EnvironmentObject var store: Store
  let meeting: Meeting
  let compact: Bool
  @Binding var summaryText: String
  @Binding var confirmGufo: Bool
  @Binding var confirmOverwrite: Bool

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      ViewThatFits(in: .horizontal) {
        actionRow
        VStack(alignment: .leading, spacing: 8) {
          HStack(spacing: 8) {
            summarizeButton
            gufoButton
            if store.processing.contains(meeting.id) {
              ProgressView().controlSize(.small)
            }
          }
          batchStatusRow
        }
      }

      NoteEditorView(
        text: $summaryText,
        placeholder: "Your editable summary will appear here.",
        fontSize: compact ? 15 : 15.5
      )
    }
  }

  private var actionRow: some View {
    HStack(spacing: 8) {
      summarizeButton
      gufoButton
      if store.processing.contains(meeting.id) {
        ProgressView().controlSize(.small)
      }
      batchStatusRow
      Spacer(minLength: 0)
    }
  }

  private var summarizeButton: some View {
    Button("Summarize locally", systemImage: "sparkles") {
      if meeting.summary.isEmpty {
        Task { await store.summarize(meeting.id) }
      } else {
        confirmOverwrite = true
      }
    }
    .buttonStyle(.bordered)
    .controlSize(.small)
    .disabled(store.processing.contains(meeting.id))
  }

  private var gufoButton: some View {
    Button("Gufo Batch") {
      confirmGufo = true
    }
    .buttonStyle(.bordered)
    .controlSize(.small)
    .disabled(store.submitting || meeting.batch?.active == true)
  }

  @ViewBuilder
  private var batchStatusRow: some View {
    if let job = meeting.batch {
      HStack(spacing: 8) {
        Text(job.status)
          .font(.caption)
          .foregroundStyle(.secondary)
        if let output = job.output, output != meeting.summary {
          Button("Use batch result") {
            store.edit(meeting.id) { $0.summary = output }
          }
          .buttonStyle(.borderedProminent)
          .controlSize(.small)
        }
      }
    }
  }
}
