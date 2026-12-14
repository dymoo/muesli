import SwiftUI

@main struct MuesliApp: App {
  @StateObject private var store = Store()
  @StateObject private var dictation = Dictation()

  var body: some Scene {
    Window("Muesli", id: "library") {
      MainWindowView()
        .environmentObject(store)
        .environmentObject(dictation)
        .tint(.pine)
        .frame(minWidth: 380, minHeight: 500)
        .onAppear { store.startBackgroundTasks() }
        .onDisappear { store.stopBackgroundTasks() }
    }
    .defaultSize(width: 1080, height: 740)
    .commands {
      CommandGroup(replacing: .newItem) {
        Button("New meeting") { store.create() }.keyboardShortcut("n")
      }
    }

    MenuBarExtra {
      MenuPanel()
        .environmentObject(store)
        .environmentObject(dictation)
    } label: {
      if dictation.listening {
        Label("Dictating", systemImage: "mic.fill")
      } else if store.active != nil {
        Label("Muesli · " + store.phase.displayLabel, systemImage: "record.circle.fill")
      } else {
        Image(systemName: "waveform.path")
      }
    }
  }
}
