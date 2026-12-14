import ScreenCaptureKit
import SwiftUI

struct SnapshotControlsView: View {
  @EnvironmentObject var store: Store
  let compact: Bool

  var body: some View {
    HStack(spacing: 8) {
      Menu {
        Button("Refresh windows") { Task { await store.refreshWindows() } }
        if !store.windows.isEmpty {
          Divider()
          ForEach(store.windows, id: \.windowID) { window in
            Button((window.owningApplication?.applicationName ?? "") + " · " + (window.title ?? ""))
            {
              store.window = window
            }
          }
        }
        if store.window != nil {
          Divider()
          Button("Take snapshot now") { Task { await store.snap() } }
          Toggle("Auto-snapshot every 20s", isOn: $store.auto)
          Divider()
          Button("Clear window selection", role: .destructive) {
            store.window = nil
            store.auto = false
          }
        }
      } label: {
        HStack(spacing: 5) {
          Image(systemName: store.window == nil ? "camera" : "camera.fill")
          Text(
            compact
              ? (store.window == nil ? "Snap" : "Window")
              : (store.window?.title ?? "Browser snapshot")
          )
          .lineLimit(1)
          .truncationMode(.tail)
        }
        .font(.system(size: 12, weight: .medium))
      }
      .menuStyle(.borderedButton)
      .controlSize(.small)
      .frame(maxWidth: compact ? 105 : 220)
      .help("Capture snapshots from a selected browser window")

      if !compact, store.window != nil {
        Button("Snapshot", systemImage: "camera") { Task { await store.snap() } }
          .buttonStyle(.bordered)
          .controlSize(.small)
        Toggle("Every 20s", isOn: $store.auto)
          .controlSize(.small)
      }
    }
  }
}
