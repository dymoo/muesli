import SwiftUI

struct SettingsSheetView: View {
  @EnvironmentObject var store: Store
  @Environment(\.dismiss) var dismiss
  @Binding var message: String

  @State private var endpoint = ""
  @State private var token = ""
  @State private var gufo = ""
  @State private var connecting = false
  @State private var connected = false

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 14) {
        DictationSettings()
        Text(
          "Allow Accessibility and Microphone. Set the Globe key to Do Nothing in Keyboard settings if macOS also responds."
        )
        .font(.caption)
        .foregroundStyle(.secondary)

        Divider()

        Text("Cloudflare Worker").font(.headline)
        Text("Sync is off for every new meeting. Credentials are stored in macOS Keychain.")
          .font(.callout)
          .foregroundStyle(.secondary)

        if !store.library.endpoint.isEmpty {
          HStack(spacing: 10) {
            Button("Verify connection") {
              verifyKeychainConnection()
            }
            .disabled(connecting || !token.isEmpty)

            if connecting { ProgressView().controlSize(.small) }
            if connected {
              Label("Verified", systemImage: "checkmark.circle.fill").foregroundStyle(Color.pine)
            }

          }
          Text(
            "Ask sends questions to your configured Worker. Each meeting still requires your approval to sync."
          )
          .font(.caption)
          .foregroundStyle(.secondary)
        }

        TextField("https://your-worker.example", text: $endpoint)
          .disabled(store.library.meetings.contains { $0.synced } || !store.library.pending.isEmpty)
        SecureField("Worker token · 32+ characters", text: $token)

        Divider()

        Text("Gufo Batch").font(.headline)
        SecureField("Muesli service key", text: $gufo)
        Text("Only submitted meetings go to Gufo. No cloud failover.")
          .font(.callout)
          .foregroundStyle(.secondary)

        Button("Save settings") {
          saveSettings()
        }
        .buttonStyle(.borderedProminent)
        .disabled(connecting)
      }
      .textFieldStyle(.roundedBorder)
    }
    .onAppear { endpoint = store.library.endpoint }
  }

  private func verifyKeychainConnection() {
    connecting = true
    connected = false
    message = ""
    Task {
      defer { connecting = false }
      do {
        try await Cloud.verifyConnection(store.library.endpoint)
        connected = true
      } catch {
        message = error.localizedDescription
      }
    }
  }

  private func saveSettings() {
    do {
      if !token.isEmpty {
        guard let url = URL(string: endpoint), url.scheme == "https", url.host != nil,
          url.query == nil, url.fragment == nil, token.count >= 32
        else { throw Problem("Enter an HTTPS URL and a token of at least 32 characters.") }
        try Vault.save(endpoint, token)
        store.library.endpoint = endpoint
        store.persist()
      }
      if !gufo.isEmpty {
        try Vault.save("gufo", gufo)
      }
      dismiss()
    } catch {
      message = error.localizedDescription
    }
  }
}
