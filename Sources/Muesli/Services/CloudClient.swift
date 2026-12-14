import Foundation
import NaturalLanguage

final class NoRedirect: NSObject, URLSessionTaskDelegate {
  func urlSession(
    _ session: URLSession,
    task: URLSessionTask,
    willPerformHTTPRedirection response: HTTPURLResponse,
    newRequest request: URLRequest,
    completionHandler: @escaping (URLRequest?) -> Void
  ) {
    completionHandler(nil)
  }
}

enum Cloud {

  static let session = URLSession(
    configuration: .ephemeral,
    delegate: NoRedirect(),
    delegateQueue: nil
  )

  static func verifyConnection(_ endpoint: String) async throws {
    let data = try await post(endpoint, "detail", ["meeting": UUID().uuidString, "since": 0])
    guard let rows = try JSONSerialization.jsonObject(with: data) as? [Any], rows.isEmpty else {
      throw Problem("Unexpected response from the Muesli API.")
    }
  }

  static func embedding(_ body: String) throws -> [Double] {
    guard let model = NLEmbedding.sentenceEmbedding(for: .english) else {
      throw Problem("English sentence embeddings unavailable")
    }
    let chunks = body.split(separator: "\n").filter { !$0.isEmpty }.prefix(60)
    let vectors = chunks.compactMap { model.vector(for: String($0.prefix(500))) }
    var sum = [Double](repeating: 0, count: 512)
    for vector in vectors where vector.count == 512 {
      for index in vector.indices {
        sum[index] += vector[index]
      }
    }
    return sum
  }

  static func post(_ url: String, _ path: String, _ payload: [String: Any]) async throws -> Data {
    guard let base = URL(string: url), base.scheme == "https", base.host != nil, base.user == nil,
      base.password == nil, let token = Vault.read(url)
    else { throw Problem("Configure an HTTPS Worker and token in Settings.") }
    var request = URLRequest(url: base.appending(path: path))
    request.httpMethod = "POST"
    request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.httpBody = try JSONSerialization.data(withJSONObject: payload)
    let (data, response) = try await session.data(for: request)
    guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
      throw Problem("Worker failed (\((response as? HTTPURLResponse)?.statusCode ?? 0))")
    }
    return data
  }

  static func send(
    _ change: Change,
    to url: String,
    snapshotURL: (String) -> URL = { FileLibraryRepository.defaultHome.appending(path: $0) }
  ) async throws {
    var payload: [String: Any] = ["meeting": change.meeting]
    if let piece = change.piece {
      payload["id"] = piece.id
      payload["revision"] = change.revision
      payload["body"] = piece.body
      payload["vector"] = try embedding(piece.body)
      if let image = piece.image {
        payload["jpeg"] = try Data(contentsOf: snapshotURL(image)).base64EncodedString()
      }
    }
    let data = try await post(url, change.piece == nil ? "delete" : "put", payload)
    guard (try JSONSerialization.jsonObject(with: data) as? [String: Bool])?["ok"] == true else {
      throw Problem("Unexpected Worker response")
    }
  }
}
