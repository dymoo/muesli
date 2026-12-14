import SwiftUI

struct MeetingTabBar: View {
  @Binding var selection: MeetingTab
  let lineCount: Int
  let snapshotCount: Int
  let compact: Bool

  var body: some View {
    HStack(spacing: 4) {
      ForEach(MeetingTab.allCases) { tab in
        let isSelected = selection == tab
        Button {
          selection = tab
        } label: {
          Text(tab.title(lineCount: lineCount, snapshotCount: snapshotCount, compact: compact))
            .font(.system(size: compact ? 12 : 12.5, weight: isSelected ? .semibold : .medium))
            .lineLimit(1)
            .minimumScaleFactor(0.85)
            .padding(.horizontal, compact ? 8 : 12)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity)
            .background(
              isSelected ? Color.pine : Color.clear,
              in: RoundedRectangle(cornerRadius: 7)
            )
            .foregroundStyle(isSelected ? Color.white : Color.primary)
        }
        .buttonStyle(.plain)
      }
    }
    .padding(3)
    .background(Color.surfaceSubtle, in: RoundedRectangle(cornerRadius: 9))
  }
}

struct RecordingPaneBar: View {
  @Binding var selection: RecordingPane
  let lineCount: Int

  var body: some View {
    HStack(spacing: 4) {
      ForEach(RecordingPane.allCases) { pane in
        let isSelected = selection == pane
        Button {
          selection = pane
        } label: {
          HStack(spacing: 5) {
            if pane == .transcript && lineCount > 0 {
              Circle()
                .fill(isSelected ? Color.white : Color.pine)
                .frame(width: 6, height: 6)
            }
            Text(pane.label(lineCount: lineCount))
              .font(.system(size: 12.5, weight: isSelected ? .semibold : .medium))
              .lineLimit(1)
          }
          .padding(.horizontal, 10)
          .padding(.vertical, 6)
          .frame(maxWidth: .infinity)
          .background(
            isSelected ? Color.pine : Color.clear,
            in: RoundedRectangle(cornerRadius: 7)
          )
          .foregroundStyle(isSelected ? Color.white : Color.primary)
        }
        .buttonStyle(.plain)
      }
    }
    .padding(3)
    .background(Color.surfaceSubtle, in: RoundedRectangle(cornerRadius: 9))
  }
}
