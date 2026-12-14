import SwiftUI

struct MemorySheetView: View {
  @EnvironmentObject var store: Store

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      Text(
        store.library.endpoint.isEmpty
          ? "Repeated topics across local meetings · rebuilt daily while open. Forget hides a term locally."
          : "Recurring terms across synced meetings · rebuilt daily at 03:15 UTC. Forget hides a term permanently."
      )
      .font(.callout)
      .foregroundStyle(.secondary)

      HStack {
        Button("Refresh") { Task { await store.memory() } }
        Button("Rebuild now") { Task { await store.memory("dream") } }
      }

      ScrollView {
        VStack(alignment: .leading, spacing: 14) {
          if store.busy {
            ProgressView()
          } else if store.question.hasPrefix("What changed across meetings about ") {
            Text(store.answer).textSelection(.enabled)
            ForEach(Array(store.results.enumerated()), id: \.offset) { offset, evidence in
              EvidenceRowView(evidence: evidence, prefix: "[\(offset + 1)] ")
            }
          }

          if store.memories.isEmpty {
            Text("No recurring topics yet. Rebuild after adding two related meetings.")
              .foregroundStyle(.secondary)
          }

          ForEach(Set(store.memories.compactMap(\.topic)).sorted(), id: \.self) { topic in
            HStack {
              Text(topic.capitalized).font(.headline)
              Spacer()
              Button("Brief me") {
                store.question =
                  "What changed across meetings about " + topic
                  + "? Include decisions and open questions."
                Task { await store.ask() }
              }
              .disabled(store.busy)
              Button("Forget") { Task { await store.memory("forget", topic: topic) } }
            }
            ForEach(store.memories.filter { $0.topic == topic }, id: \.identity) { item in
              EvidenceRowView(evidence: item, prefix: "")
            }
            Divider()
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
      }
      .task { await store.memory() }
    }
  }
}
