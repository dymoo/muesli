import AppKit
import SwiftUI

@MainActor final class DictationHUD {
  private var panel: NSPanel?

  isolated deinit {
    panel?.orderOut(nil)
  }

  func show(message: String, listening: Bool) {
    let hud =
      panel
      ?? NSPanel(
        contentRect: NSRect(x: 0, y: 0, width: 330, height: 46),
        styleMask: [.borderless, .nonactivatingPanel],
        backing: .buffered,
        defer: false
      )
    panel = hud
    hud.level = .floating
    hud.isOpaque = false
    hud.backgroundColor = .clear
    hud.ignoresMouseEvents = true
    hud.hidesOnDeactivate = false
    hud.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
    hud.contentView = NSHostingView(
      rootView: HStack {
        Image(systemName: listening ? "mic.fill" : "waveform")
          .foregroundStyle(listening ? Color.red : Color.pine)
        Text(message).font(.system(size: 13, weight: .medium))
      }
      .frame(width: 330, height: 46)
      .background(.regularMaterial, in: Capsule())
    )
    if let screen = NSScreen.main?.visibleFrame {
      hud.setFrameOrigin(NSPoint(x: screen.midX - 165, y: screen.minY + 40))
    }
    hud.orderFrontRegardless()
  }

  func hide() {
    panel?.orderOut(nil)
  }
}
