import SwiftUI

struct SyncSheetView: View {
  @EnvironmentObject var store: Store
  @Environment(\.dismiss) var dismiss
  @State private var shareImages = false

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      Text(
        "Send this meeting’s title, notes, summary, transcript, speaker names and browser OCR to \(store.library.endpoint)? Future changes to this meeting sync automatically. Audio stays on this Mac."
      )
      Toggle("Also upload browser screenshots", isOn: $shareImages)
      Button("Enable sync for this meeting") {
        if let id = store.selected {
          store.edit(id) {
            $0.synced = true
            $0.shareImages = shareImages
          }
        }
        dismiss()
      }
      .buttonStyle(.borderedProminent)
      Spacer()
    }
  }
}
