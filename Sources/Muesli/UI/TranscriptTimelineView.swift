import SwiftUI

struct TranscriptTimelineView: View {
  @EnvironmentObject var store: Store
  let meeting: Meeting
  var onlyImages = false
  var showLiveHeader = true

  @State private var renamingKey = ""
  @State private var draftName = ""
  @State private var follow = true

  var body: some View {
    let lines = meeting.lines.filter { !onlyImages || $0.image != nil }
    VStack(spacing: 10) {
      if showLiveHeader && store.active == meeting.id {
        HStack {
          Text("Live transcript")
            .font(.subheadline.weight(.semibold))
          Spacer()
          Toggle("Follow", isOn: $follow)
            .toggleStyle(.switch)
            .controlSize(.mini)
        }
      }

      ScrollViewReader { reader in
        ScrollView {
          LazyVStack(alignment: .leading, spacing: 16) {
            if lines.isEmpty {
              Text(onlyImages ? "No browser snapshots." : "Waiting for transcript…")
                .font(.callout)
                .foregroundStyle(.secondary)
                .padding(.top, 4)
            }
            ForEach(lines) { line in
              VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                  Button(meeting.label(line)) {
                    renamingKey = line.speaker
                    draftName = meeting.label(line)
                  }
                  .buttonStyle(.plain)
                  .font(.system(size: 13.5, weight: .semibold))
                  .foregroundStyle(Color.pine)
                  .help("Rename speaker throughout meeting")

                  Text(clock(line.seconds))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                }

                if let image = line.image {
                  let url = store.snapshotURL(for: image)
                  if let nsImage = NSImage(contentsOf: url) {
                    Image(nsImage: nsImage)
                      .resizable()
                      .scaledToFit()
                      .clipShape(RoundedRectangle(cornerRadius: 10))
                      .onTapGesture { NSWorkspace.shared.open(url) }
                  }
                }

                Text(line.text)
                  .font(.system(size: 14.5))
                  .textSelection(.enabled)
                  .lineSpacing(3)
                  .fixedSize(horizontal: false, vertical: true)
              }
              .id(line.id)
            }
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.bottom, 12)
        }
        .onAppear {
          if let target = store.focusLine {
            DispatchQueue.main.async {
              reader.scrollTo(target, anchor: .center)
              store.focusLine = nil
            }
          }
        }
        .onChange(of: lines.count) {
          if follow, store.active == meeting.id, let last = lines.last {
            reader.scrollTo(last.id, anchor: .bottom)
          }
        }
      }
    }
    .alert(
      "Name this speaker",
      isPresented: Binding(get: { !renamingKey.isEmpty }, set: { if !$0 { renamingKey = "" } })
    ) {
      TextField("Name", text: $draftName)
      Button("Save") {
        let key = renamingKey
        store.edit(meeting.id) { $0.names[key] = draftName }
      }
      Button("Cancel", role: .cancel) {}
    }
  }
}
