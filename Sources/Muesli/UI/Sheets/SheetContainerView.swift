import SwiftUI

struct SheetContainerView: View {
  @EnvironmentObject var store: Store
  @Environment(\.dismiss) var dismiss
  let route: SheetRoute
  @State private var message = ""

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      HStack {
        Text(route.title).font(.title.weight(.semibold))
        Spacer()
        Button("Done") { dismiss() }.keyboardShortcut(.cancelAction)
      }
      Divider()

      switch route {
      case .settings:
        SettingsSheetView(message: $message)
      case .sync:
        SyncSheetView()
      case .ask:
        AskSheetView()
      case .memory:
        MemorySheetView()
      case .inbox:
        InboxSheetView()
      }

      if !message.isEmpty {
        Text(message).font(.callout).foregroundStyle(.orange)
      }
      if !store.error.isEmpty {
        Text(store.error).font(.callout).foregroundStyle(.orange).textSelection(.enabled)
      }
    }
    .padding(22)
    .frame(minWidth: 360, idealWidth: 520, maxWidth: 620, minHeight: 400, idealHeight: 520)
  }
}

struct EvidenceRowView: View {
  @EnvironmentObject var store: Store
  @Environment(\.dismiss) var dismiss
  let evidence: Evidence
  let prefix: String

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      Button(prefix + (store.meeting(evidence.meeting)?.title ?? "Meeting")) {
        store.jumpToEvidence(evidence)
        dismiss()
      }
      .buttonStyle(.link)
      Text(evidence.body.prefix(500))
        .font(.callout)
        .textSelection(.enabled)
        .foregroundStyle(.secondary)
    }
  }
}
