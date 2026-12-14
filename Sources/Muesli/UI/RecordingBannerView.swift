import SwiftUI

struct RecordingBannerView: View {
  @EnvironmentObject var store: Store
  let activeID: String
  let layout: LayoutMode

  private var isViewingActiveMeeting: Bool {
    store.selected == activeID
      && !(layout.usesSingleColumnNavigation && store.showingCompactLibrary)
  }

  var body: some View {
    HStack(spacing: layout == .compact ? 8 : 12) {
      HStack(spacing: 7) {
        Circle()
          .fill(Color.red)
          .frame(width: 8, height: 8)
          .accessibilityHidden(true)

        Text(store.phase.displayLabel)
          .font(.system(size: 13, weight: .semibold))
          .lineLimit(1)

        if store.phase.isRecording {
          Text(store.starting, style: .timer)
            .font(.system(size: 13, weight: .medium).monospacedDigit())
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }

        if layout.showsExtendedRecordingMetadata && store.phase.isRecording {
          Text("· Mic + system audio")
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }
      }
      .layoutPriority(1)

      Spacer(minLength: 4)

      if !isViewingActiveMeeting {
        Button {
          store.open(activeID)
        } label: {
          Text(layout == .compact ? "Return" : (store.meeting(activeID)?.title ?? "Return"))
            .lineLimit(1)
            .truncationMode(.tail)
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
        .frame(maxWidth: layout == .compact ? 72 : 200)
      }

      Button {
        Task { await store.stop() }
      } label: {
        Label("Stop", systemImage: "stop.fill")
          .font(.system(size: 12, weight: .semibold))
          .foregroundStyle(.white)
          .padding(.horizontal, layout == .compact ? 11 : 13)
          .padding(.vertical, layout == .compact ? 5 : 6)
          .background(
            store.phase.isRecording ? Color.red : Color.red.opacity(0.45),
            in: Capsule()
          )
      }
      .buttonStyle(.plain)
      .disabled(!store.phase.isRecording)
      .accessibilityLabel("Stop recording")
    }
    .padding(.horizontal, layout.horizontalPadding)
    .padding(.vertical, 9)
    .background(Color.recordingBannerFill)
    .overlay(alignment: .bottom) {
      Divider()
    }
  }
}
