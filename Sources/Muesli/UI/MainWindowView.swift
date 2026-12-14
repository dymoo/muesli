import SwiftUI
import UniformTypeIdentifiers

struct MainWindowView: View {
  @EnvironmentObject var store: Store
  @StateObject private var web = LocalWeb()
  @State private var search = ""
  @State private var sidebarVisible = true
  @State private var deleting: Meeting?
  @State private var confirmDelete = false
  @State private var importFile = false

  var body: some View {
    GeometryReader { proxy in
      let layout = LayoutMode.forWidth(proxy.size.width)
      VStack(spacing: 0) {
        if let activeID = store.active {
          RecordingBannerView(activeID: activeID, layout: layout)
        }

        if !store.error.isEmpty {
          errorStrip(layout: layout)
        }

        if layout.usesSingleColumnNavigation {
          compactShell(layout: layout)
        } else {
          regularShell(layout: layout)
        }
      }
      .toolbar {
        if !layout.usesSingleColumnNavigation {
          regularToolbarItems
        }
      }
    }
    .onChange(of: store.selected) {
      if store.activeSheet == nil && store.focusLine == nil {
        store.tab = .notes
      }
    }
    .sheet(item: $store.activeSheet) { route in
      SheetContainerView(route: route).environmentObject(store)
    }
    .confirmationDialog(
      "Delete meeting and synced sources?",
      isPresented: $confirmDelete,
      presenting: deleting
    ) { meeting in
      Button("Delete permanently", role: .destructive) { store.delete(meeting) }
    } message: { _ in
      Text("Cloud deletion is queued until connected. Gufo job files expire separately.")
    }
    .fileImporter(isPresented: $importFile, allowedContentTypes: [.audio, .plainText]) { result in
      do {
        let url = try result.get()
        let text =
          url.pathExtension.lowercased() == "txt"
          ? try String(contentsOf: url, encoding: .utf8) : nil
        Task {
          await store.accept(
            ImportRequest(
              id: UUID().uuidString,
              title: url.deletingPathExtension().lastPathComponent,
              path: url.path,
              transcript: text
            )
          )
        }
      } catch {
        store.error = error.localizedDescription
      }
    }
  }

  private func errorStrip(layout: LayoutMode) -> some View {
    HStack(spacing: 8) {
      Text(store.error)
        .font(.callout)
        .textSelection(.enabled)
        .lineLimit(3)
      Spacer(minLength: 4)
      Button("Dismiss") { store.error = "" }
        .controlSize(.small)
    }
    .padding(.horizontal, layout.horizontalPadding)
    .padding(.vertical, 8)
    .background(Color.warningBannerFill)
  }

  @ViewBuilder
  private func compactShell(layout: LayoutMode) -> some View {
    if store.showingCompactLibrary || store.current == nil {
      LibrarySidebarView(
        search: $search,
        compact: true,
        onImport: { importFile = true },
        onOpenMeeting: { id in store.open(id) }
      )
      .frame(maxWidth: .infinity, maxHeight: .infinity)
    } else if let meeting = store.current {
      VStack(spacing: 0) {
        compactHeaderBar(for: meeting)
        Divider()
        MeetingWorkspaceView(meeting: meeting, layout: layout)
          .id(meeting.id)
      }
    }
  }

  private func compactHeaderBar(for meeting: Meeting) -> some View {
    HStack(spacing: 8) {
      Button {
        store.showingCompactLibrary = true
      } label: {
        HStack(spacing: 4) {
          Image(systemName: "chevron.left")
            .font(.system(size: 12, weight: .semibold))
          Text("Meetings")
            .font(.system(size: 13, weight: .medium))
          if !store.pendingImports.isEmpty {
            Circle().fill(Color.pine).frame(width: 6, height: 6)
          }
        }
      }
      .buttonStyle(.bordered)
      .controlSize(.small)

      Spacer(minLength: 4)

      Button {
        store.create()
      } label: {
        Image(systemName: "square.and.pencil")
      }
      .buttonStyle(.bordered)
      .controlSize(.small)
      .help("New meeting")
      .accessibilityLabel("New meeting")

      Menu {
        Button(
          web.running ? "Stop web view" : "Open web view",
          systemImage: web.running ? "stop.circle" : "globe"
        ) {
          toggleWeb()
        }
        if !meeting.synced {
          Button("Sync meeting", systemImage: "icloud.and.arrow.up") {
            store.activeSheet = store.library.endpoint.isEmpty ? .settings : .sync
          }
        }
        Button("Copy notes", systemImage: "doc.on.doc") {
          store.copyNotes(for: meeting)
        }
        Divider()
        Button("Ask across meetings", systemImage: "sparkles") { store.activeSheet = .ask }
        Button("Memory", systemImage: "square.stack.3d.up") { store.activeSheet = .memory }
        Button("Settings", systemImage: "gearshape") { store.activeSheet = .settings }
        Divider()
        Button("Delete meeting", systemImage: "trash", role: .destructive) {
          deleting = meeting
          confirmDelete = true
        }
        .disabled(
          meeting.id == store.active || meeting.typedState == .importing || store.submitting
        )
      } label: {
        Image(systemName: "ellipsis.circle")
      }
      .menuStyle(.borderedButton)
      .controlSize(.small)
      .fixedSize()
      .accessibilityLabel("More actions")
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 8)
  }

  private func regularShell(layout: LayoutMode) -> some View {
    HStack(spacing: 0) {
      if sidebarVisible {
        LibrarySidebarView(
          search: $search,
          compact: false,
          onImport: { importFile = true },
          onOpenMeeting: { id in store.open(id) }
        )
        .frame(width: 256)
        Divider()
      }

      if let meeting = store.current {
        MeetingWorkspaceView(meeting: meeting, layout: layout)
          .id(meeting.id)
      } else {
        emptyState
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }

  private var emptyState: some View {
    ContentUnavailableView {
      Label("Your meeting notebook", systemImage: "waveform.and.mic")
    } description: {
      Text(
        "Start with a blank note, choose a calendar event or import a recording.\nAudio processing stays on this Mac."
      )
    } actions: {
      Button("New meeting") { store.create() }.buttonStyle(.borderedProminent)
      Button("Import audio") { importFile = true }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }

  @ToolbarContentBuilder
  private var regularToolbarItems: some ToolbarContent {
    ToolbarItem(placement: .navigation) {
      Button {
        withAnimation(.easeInOut(duration: 0.18)) { sidebarVisible.toggle() }
      } label: {
        Image(systemName: "sidebar.leading")
      }
      .help(sidebarVisible ? "Hide sidebar" : "Show sidebar")
    }

    ToolbarItemGroup(placement: .primaryAction) {
      Button(
        web.running ? "Stop web view" : "Open web view",
        systemImage: web.running ? "stop.circle" : "globe"
      ) {
        toggleWeb()
      }

      if let meeting = store.current {
        if !meeting.synced {
          Button("Sync", systemImage: "icloud.and.arrow.up") {
            store.activeSheet = store.library.endpoint.isEmpty ? .settings : .sync
          }
        }
        Button("Copy notes", systemImage: "doc.on.doc") {
          store.copyNotes(for: meeting)
        }
        Button("Delete", systemImage: "trash") {
          deleting = meeting
          confirmDelete = true
        }
        .disabled(
          meeting.id == store.active || meeting.typedState == .importing || store.submitting
        )
      }
    }
  }

  private func toggleWeb() {
    do {
      try web.toggle()
    } catch {
      store.error = error.localizedDescription
    }
  }
}
