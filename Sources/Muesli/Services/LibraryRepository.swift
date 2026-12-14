import Foundation

protocol LibraryStorePersistence {
  var homeURL: URL { get }
  func prepareDirectories() throws
  func loadLibrary() throws -> Library?
  func saveLibrary(_ library: Library) throws
  func loadInboxRequests() -> [ImportRequest]
  func removeInboxRequest(id: String)
  func saveSnapshot(_ data: Data, named filename: String) throws
  func removeSnapshot(named filename: String)
  func snapshotURL(named filename: String) -> URL
}

struct FileLibraryRepository: LibraryStorePersistence {
  let homeURL: URL

  static let defaultHome = URL.applicationSupportDirectory.appending(
    path: "Muesli", directoryHint: .isDirectory)

  init(homeURL: URL = FileLibraryRepository.defaultHome) {
    self.homeURL = homeURL
  }

  private var libraryFile: URL {
    homeURL.appending(path: "library.json")
  }

  private var inboxDirectory: URL {
    homeURL.appending(path: "Inbox", directoryHint: .isDirectory)
  }

  func prepareDirectories() throws {
    try FileManager.default.createDirectory(
      at: inboxDirectory,
      withIntermediateDirectories: true,
      attributes: [.posixPermissions: 0o700]
    )
  }

  func loadLibrary() throws -> Library? {
    guard FileManager.default.fileExists(atPath: libraryFile.path) else { return nil }
    let data = try Data(contentsOf: libraryFile)
    return try JSONDecoder().decode(Library.self, from: data)
  }

  func saveLibrary(_ library: Library) throws {
    let encoded = try JSONEncoder().encode(library)
    try encoded.write(to: libraryFile, options: .atomic)
  }

  func loadInboxRequests() -> [ImportRequest] {
    let urls =
      (try? FileManager.default.contentsOfDirectory(
        at: inboxDirectory, includingPropertiesForKeys: nil)) ?? []
    return urls.filter { $0.pathExtension == "json" }.compactMap { url in
      guard let data = try? Data(contentsOf: url),
        let item = try? JSONDecoder().decode(ImportRequest.self, from: data),
        item.id == url.deletingPathExtension().lastPathComponent
      else { return nil }
      return item
    }
  }

  func removeInboxRequest(id: String) {
    try? FileManager.default.removeItem(at: inboxDirectory.appending(path: "\(id).json"))
  }

  func saveSnapshot(_ data: Data, named filename: String) throws {
    try data.write(to: snapshotURL(named: filename), options: .atomic)
  }

  func removeSnapshot(named filename: String) {
    try? FileManager.default.removeItem(at: snapshotURL(named: filename))
  }

  func snapshotURL(named filename: String) -> URL {
    homeURL.appending(path: filename)
  }
}

final class InMemoryLibraryRepository: LibraryStorePersistence {
  let homeURL: URL
  var library: Library?
  var inbox: [ImportRequest]
  var snapshots: [String: Data] = [:]
  var failLoad = false

  init(
    library: Library? = nil,
    inbox: [ImportRequest] = [],
    homeURL: URL = FileManager.default.temporaryDirectory.appending(
      path: "muesli-memory-\(UUID().uuidString)", directoryHint: .isDirectory)
  ) {
    self.library = library
    self.inbox = inbox
    self.homeURL = homeURL
  }

  func prepareDirectories() throws {}

  func loadLibrary() throws -> Library? {
    if failLoad { throw Problem("Synthetic load failure") }
    return library
  }

  func saveLibrary(_ library: Library) throws {
    self.library = library
  }

  func loadInboxRequests() -> [ImportRequest] {
    inbox
  }

  func removeInboxRequest(id: String) {
    inbox.removeAll { $0.id == id }
  }

  func saveSnapshot(_ data: Data, named filename: String) throws {
    snapshots[filename] = data
  }

  func removeSnapshot(named filename: String) {
    snapshots.removeValue(forKey: filename)
  }

  func snapshotURL(named filename: String) -> URL {
    homeURL.appending(path: filename)
  }
}
