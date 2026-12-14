import SwiftUI

struct LibrarySidebarView: View {
  @EnvironmentObject var store: Store
  @Binding var search: String
  let compact: Bool
  let onImport: () -> Void
  let onOpenMeeting: (String) -> Void

  var body: some View {
    VStack(spacing: 10) {
      HStack(spacing: 8) {
        Button {
          store.create()
        } label: {
          Label("New meeting", systemImage: "square.and.pencil")
            .font(.system(size: 13.5, weight: .semibold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(Color.pine, in: RoundedRectangle(cornerRadius: 9))
        }
        .buttonStyle(.plain)

        if compact, store.current != nil {
          Button("Done") {
            store.showingCompactLibrary = false
          }
          .controlSize(.large)
          .buttonStyle(.bordered)
        }
      }

      TextField("Search meetings", text: $search)
        .textFieldStyle(.roundedBorder)

      HStack(spacing: 8) {
        Button {
          store.activeSheet = .ask
        } label: {
          Label("Ask", systemImage: "sparkles")
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .controlSize(.small)

        Button {
          store.activeSheet = .memory
        } label: {
          Label("Memory", systemImage: "square.stack.3d.up")
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
      }

      ScrollView {
        LazyVStack(alignment: .leading, spacing: 14) {
          if !store.pendingImports.isEmpty {
            sectionHeader("MCP inbox")
            VStack(spacing: 4) {
              ForEach(store.pendingImports) { item in
                Button {
                  store.activeSheet = .inbox
                } label: {
                  HStack {
                    Image(systemName: "tray.full")
                      .foregroundStyle(Color.pine)
                    Text(item.title).lineLimit(1)
                    Spacer()
                    Image(systemName: "chevron.right")
                      .font(.caption2)
                      .foregroundStyle(.tertiary)
                  }
                  .padding(.horizontal, 10)
                  .padding(.vertical, 7)
                  .background(Color.pineTint, in: RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
              }
            }
          }

          if !store.events.isEmpty {
            sectionHeader("Upcoming")
            VStack(spacing: 4) {
              ForEach(store.events) { event in
                Button {
                  store.create(event.title)
                } label: {
                  VStack(alignment: .leading, spacing: 2) {
                    Text(event.title)
                      .font(.system(size: 13, weight: .medium))
                      .lineLimit(1)
                    Text(event.start.formatted(date: .abbreviated, time: .shortened))
                      .font(.caption)
                      .foregroundStyle(.secondary)
                  }
                  .frame(maxWidth: .infinity, alignment: .leading)
                  .padding(.horizontal, 10)
                  .padding(.vertical, 7)
                  .background(Color.surfaceSubtle, in: RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
              }
            }
          }

          sectionHeader("Meetings")
          let filtered = store.filterMeetings(matching: search)
          if filtered.isEmpty {
            Text(search.isEmpty ? "No meetings yet." : "No matching meetings.")
              .font(.callout)
              .foregroundStyle(.secondary)
              .padding(.horizontal, 6)
          } else {
            VStack(spacing: 3) {
              ForEach(filtered) { meeting in
                meetingRow(meeting)
              }
            }
          }
        }
        .padding(.vertical, 2)
      }

      Divider()

      HStack(spacing: 12) {
        Button("Import", systemImage: "tray.and.arrow.down") { onImport() }
          .disabled(store.active != nil || store.importing)
        Button("Calendar", systemImage: "calendar") { Task { await store.refreshCalendar() } }
        Spacer()
        Button {
          store.activeSheet = .settings
        } label: {
          Image(systemName: "gearshape")
        }
        .help("Settings")
        .accessibilityLabel("Settings")
      }
      .buttonStyle(.borderless)
      .font(.system(size: 12, weight: .medium))

      Text(store.syncStatusText)
        .font(.caption)
        .foregroundStyle(.secondary)
        .lineLimit(2)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    .padding(14)
    .background(compact ? Color.clear : Color.surfaceSubtle)
  }

  private func sectionHeader(_ title: String) -> some View {
    Text(title)
      .font(.caption.weight(.semibold))
      .foregroundStyle(.secondary)
      .padding(.horizontal, 6)
  }

  private func meetingRow(_ meeting: Meeting) -> some View {
    let isSelected = meeting.id == store.selected
    return Button {
      onOpenMeeting(meeting.id)
    } label: {
      VStack(alignment: .leading, spacing: 4) {
        Text(meeting.title.isEmpty ? "Untitled" : meeting.title)
          .font(.system(size: 13.5, weight: isSelected ? .semibold : .medium))
          .lineLimit(1)
        HStack(spacing: 6) {
          if meeting.id == store.active {
            Circle().fill(Color.red).frame(width: 7, height: 7)
          }
          Text(meeting.date.formatted(date: .abbreviated, time: .shortened))
            .lineLimit(1)
          if meeting.synced {
            Image(systemName: "icloud")
          }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(.horizontal, 10)
      .padding(.vertical, 8)
      .background(
        isSelected ? Color.pineTint : Color.clear,
        in: RoundedRectangle(cornerRadius: 8)
      )
    }
    .buttonStyle(.plain)
  }
}
