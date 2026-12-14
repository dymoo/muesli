import Foundation

struct HoldKey: Equatable {
  enum Action: Equatable {
    case start
    case release
    case cancel
    case ignore
  }

  var down = false

  mutating func handle(fn: Bool, isFnKey: Bool, chord: Bool) -> Action {
    if down && chord {
      down = false
      return .cancel
    }
    guard isFnKey else { return .ignore }
    if !fn && down {
      down = false
      return .release
    }
    if fn && !down && !chord {
      down = true
      return .start
    }
    return .ignore
  }
}
