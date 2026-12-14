import SwiftUI

struct MenuPanel: View {
  @EnvironmentObject var store: Store
  @Environment(\.openWindow) var openWindow

  var body: some View {
    Button("Show Muesli") {
      openWindow(id: "library")
      NSApp.activate(ignoringOtherApps: true)
    }
    DictationSettings()
    if store.active != nil {
      Divider()
      Text(store.phase.displayLabel)
      Button("Stop recording") { Task { await store.stop() } }
        .disabled(!store.phase.isRecording)
    }
  }
}
