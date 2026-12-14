import SwiftUI

struct InboxSheetView: View {
  @EnvironmentObject var store: Store
  @Environment(\.dismiss) var dismiss

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 14) {
        if store.pendingImports.isEmpty {
          Text("No queued MCP imports.")
            .foregroundStyle(.secondary)
        }
        ForEach(store.pendingImports) { item in
          VStack(alignment: .leading, spacing: 6) {
            Text(item.title).bold()
            Text(item.path ?? String(item.transcript?.prefix(300) ?? ""))
              .font(.callout)
              .foregroundStyle(.secondary)
              .textSelection(.enabled)
            HStack {
              Button("Import locally") {
                Task { await store.accept(item) }
                dismiss()
              }
              .buttonStyle(.borderedProminent)
              .disabled(store.importing || store.active != nil)
              Button("Discard") { store.dismiss(item) }
            }
            Divider()
          }
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  }
}
