import Foundation
import NaturalLanguage

enum Retrieval {
  struct Hit: Codable {
    let index: Int
    let excerpt: String
    let score: Double
  }

  static func rank(_ query: String, documents: [String], limit: Int) -> [Hit] {
    let model = NLEmbedding.sentenceEmbedding(for: .english)
    let question = model?.vector(for: String(query.prefix(500)))
    let tokens = terms(query)
    let related =
      synonyms
      .filter { !$0.isDisjoint(with: tokens) }
      .reduce(into: Set<String>()) { $0.formUnion($1) }
      .subtracting(tokens)
    var hits = [Hit]()
    for (index, document) in documents.enumerated() {
      var best: Hit?
      var rest = document[...]
      while !rest.isEmpty {
        let excerpt = String(rest.prefix(500))
        let words = terms(excerpt)
        let overlap = words.intersection(tokens).count
        let similarTerms = words.intersection(related).count
        var similarity = 0.0
        if let question, let vector = model?.vector(for: excerpt) {
          var dot = 0.0
          var normA = 0.0
          var normB = 0.0
          for offset in vector.indices {
            dot += question[offset] * vector[offset]
            normA += question[offset] * question[offset]
            normB += vector[offset] * vector[offset]
          }
          if normA * normB > 0 { similarity = dot / sqrt(normA * normB) }
        }
        let score = similarity + 0.35 * Double(overlap) + 0.25 * Double(similarTerms)
        if overlap + similarTerms > 0 || similarity > 0.30, score > (best?.score ?? -.infinity) {
          best = Hit(index: index, excerpt: excerpt, score: score)
        }
        if rest.count <= 500 { break }
        rest = rest.dropFirst(425)
      }
      if let best { hits.append(best) }
    }
    return Array(
      hits
        .sorted { $0.score == $1.score ? $0.index < $1.index : $0.score > $1.score }
        .prefix(limit)
    )
  }

  private static let synonyms: [Set<String>] = [
    ["cost", "costs", "pricing", "price", "expensive", "budget", "spend", "fee", "fees"],
    ["release", "launch", "rollout", "ship", "deploy", "deployment"],
    ["deadline", "due", "timeline", "eta"],
    ["assigned", "owner", "responsible", "owns", "handles"],
    ["delivery", "deliveries", "shipping", "shipment"],
    ["decided", "decision", "agreed", "approved", "confirmed"],
    ["issue", "problem", "blocker", "risk", "blocked"],
  ]

  private static func terms(_ text: String) -> Set<String> {
    let words: [Substring] = text.lowercased().split { !$0.isLetter && !$0.isNumber }
    return Set(words.filter { $0.count >= 3 }.map(String.init)).subtracting([
      "the", "with", "what", "which", "when", "where", "how", "was", "are", "did", "for", "who",
      "about", "and", "our", "from", "that", "have",
    ])
  }
}

#if MUESLI_LOOKUP
  @main enum Lookup {
    struct Request: Decodable {
      let query: String
      let documents: [String]
      let limit: Int
    }

    static func main() throws {
      let input = try JSONDecoder().decode(
        Request.self, from: FileHandle.standardInput.readDataToEndOfFile())
      let hits = Retrieval.rank(input.query, documents: input.documents, limit: input.limit)
      FileHandle.standardOutput.write(try JSONEncoder().encode(hits))
    }
  }
#endif
