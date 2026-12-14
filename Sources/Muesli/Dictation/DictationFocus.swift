import AppKit
import Carbon

struct DictationFocus {
  let pid: pid_t
  let element: AXUIElement
  let selection: CFTypeRef?

  private static func attribute(_ element: AXUIElement, _ key: String) -> CFTypeRef? {
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, key as CFString, &value) == .success else {
      return nil
    }
    return value
  }

  static func current() -> DictationFocus? {
    guard !IsSecureEventInputEnabled(),
      let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier
    else { return nil }
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, 0.25)
    guard let object = attribute(app, kAXFocusedUIElementAttribute),
      CFGetTypeID(object) == AXUIElementGetTypeID()
    else { return nil }
    let element = object as! AXUIElement
    AXUIElementSetMessagingTimeout(element, 0.25)
    guard (attribute(element, kAXSubroleAttribute) as? String) != kAXSecureTextFieldSubrole else {
      return nil
    }
    return DictationFocus(
      pid: pid,
      element: element,
      selection: attribute(element, kAXSelectedTextRangeAttribute)
    )
  }

  func insert(_ text: String) -> Bool {
    guard let current = Self.current(), current.pid == pid, CFEqual(current.element, element) else {
      return false
    }
    if let selection {
      guard let now = current.selection, CFEqual(selection, now) else { return false }
    }
    let result = AXUIElementSetAttributeValue(
      element, kAXSelectedTextAttribute as CFString, text as CFString)
    if result == .success { return true }
    // Only fall back for a known text control that definitely rejected the write.
    // A timeout is ambiguous and retrying it might duplicate the insertion.
    guard result == .attributeUnsupported || result == .notImplemented,
      let role = Self.attribute(element, kAXRoleAttribute) as? String,
      [kAXTextFieldRole, kAXTextAreaRole, kAXComboBoxRole].contains(role),
      let check = Self.current(), check.pid == pid, CFEqual(check.element, element),
      let source = CGEventSource(stateID: .privateState)
    else { return false }
    for chunk in Self.chunks(text) {
      guard NSWorkspace.shared.frontmostApplication?.processIdentifier == pid,
        !IsSecureEventInputEnabled(),
        let down = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: true),
        let up = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: false)
      else { return false }
      down.flags = []
      up.flags = []
      down.keyboardSetUnicodeString(stringLength: chunk.count, unicodeString: chunk)
      up.keyboardSetUnicodeString(stringLength: chunk.count, unicodeString: chunk)
      down.postToPid(pid)
      up.postToPid(pid)
    }
    return true
  }

  static func chunks(_ text: String) -> [[UInt16]] {
    var result = [[UInt16]]()
    var chunk = [UInt16]()
    for scalar in text.unicodeScalars {
      let units = String(scalar).utf16
      if chunk.count + units.count > 20 {
        result.append(chunk)
        chunk = []
      }
      chunk.append(contentsOf: units)
    }
    if !chunk.isEmpty { result.append(chunk) }
    return result
  }
}
