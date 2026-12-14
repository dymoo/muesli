import SwiftUI

struct AskSheetView: View {
  @EnvironmentObject var store: Store

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack {
        TextField("Ask across meetings", text: $store.question)
          .textFieldStyle(.roundedBorder)
          .onSubmit { Task { await store.ask() } }
        Button("Ask") { Task { await store.ask() } }
          .disabled(store.busy)
      }

      if store.busy {
        ProgressView().controlSize(.small)
      }

      ScrollView {
        VStack(alignment: .leading, spacing: 14) {
          if !store.answer.isEmpty {
            Text(store.answer).textSelection(.enabled)
          }
          ForEach(Array(store.results.enumerated()), id: \.offset) { offset, evidence in
            EvidenceRowView(evidence: evidence, prefix: "[\(offset + 1)] ")
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
      }
    }
  }
}
