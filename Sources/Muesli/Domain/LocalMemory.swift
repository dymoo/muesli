import Foundation

struct LocalMemory: Codable, Equatable, Sendable {
  var hidden = Set<String>()
  var generated = Date.distantPast
  var topics = [String]()

  static let ignore = Set(
    "that this will from with into have about there their they what when which then them would could should your were been just next also some more than these those meeting notes summary remote team please going after before need review very want agreed action items decisions follow browser imported untitled complete changed across meetings include open questions"
      .split(separator: " ")
      .map(String.init)
  )

  static func words(_ text: String) -> Set<String> {
    let parts: [Substring] = text.lowercased().split(whereSeparator: { !$0.isLetter })
    return Set(parts.filter { $0.count >= 4 && $0.count <= 40 }.map(String.init))
      .subtracting(ignore)
  }

  static func index(_ meetings: [Meeting], filter: Set<String>? = nil) -> [String: [Evidence]] {
    var groups = [String: [Evidence]]()
    for meeting in meetings {
      var used = Set<String>()
      let pieces = meeting.pieces.filter { $0.id != "state" }
      for piece in pieces where !piece.body.isEmpty {
        let candidateWords = words(piece.body).subtracting(used)
        for word in candidateWords where filter?.contains(word) ?? true {
          used.insert(word)
          groups[word, default: []].append(
            Evidence(
              meeting: meeting.id,
              id: piece.id,
              body: String(piece.body.prefix(700)),
              topic: word
            )
          )
        }
      }
    }
    return groups.filter { $0.value.count >= 2 }
  }

  mutating func rebuild(_ meetings: [Meeting], now: Date = Date()) {
    let counts = Self.index(meetings).mapValues(\.count)
    topics = Array(
      counts.keys
        .filter { !hidden.contains($0) }
        .sorted { left, right in
          counts[left] == counts[right]
            ? left < right : counts[left, default: 0] > counts[right, default: 0]
        }
        .prefix(40)
    )
    generated = now
  }

  func evidence(_ meetings: [Meeting]) -> [Evidence] {
    Self.index(meetings, filter: Set(topics).subtracting(hidden)).flatMap { $0.value }
  }
}
