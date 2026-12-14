import SwiftUI

struct DictationSettings: View {
  @EnvironmentObject var dictation: Dictation

  var body: some View {
    Toggle(
      "Hold fn to dictate in any app",
      isOn: Binding(get: { dictation.enabled }, set: { dictation.toggle($0) })
    )
    if dictation.enabled && !dictation.ready {
      Text(dictation.status)
      Button("Retry dictation setup") { Task { await dictation.prepare(prompt: true) } }
      Button("Open Accessibility") {
        NSWorkspace.shared.open(
          URL(
            string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
        )
      }
    }
    if !dictation.recovery.isEmpty {
      Button("Copy uninserted dictation") { dictation.copy() }
      Button("Discard uninserted dictation") { dictation.discard() }
    }
  }
}
