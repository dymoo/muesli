import AVFoundation
import XCTest

@testable import Muesli

final class DictationTests: XCTestCase {
  func testStandaloneFnAndShortcutCancellation() {
    var key = HoldKey()
    XCTAssertEqual(key.handle(fn: true, isFnKey: false, chord: false), .ignore)
    XCTAssertEqual(key.handle(fn: true, isFnKey: true, chord: true), .ignore)
    XCTAssertEqual(key.handle(fn: true, isFnKey: true, chord: false), .start)
    XCTAssertEqual(key.handle(fn: true, isFnKey: true, chord: false), .ignore)
    XCTAssertEqual(key.handle(fn: false, isFnKey: true, chord: false), .release)
    XCTAssertEqual(key.handle(fn: true, isFnKey: true, chord: false), .start)
    XCTAssertEqual(key.handle(fn: true, isFnKey: false, chord: true), .cancel)
    XCTAssertEqual(key.handle(fn: false, isFnKey: true, chord: false), .ignore)
  }
  func testUnicodeChunks() {
    let text = String(repeating: "a", count: 19) + "👩‍💻 here’s a café — £500"
    let chunks = DictationFocus.chunks(text)
    XCTAssertTrue(chunks.allSatisfy { $0.count <= 20 })
    XCTAssertEqual(chunks.map { String(decoding: $0, as: UTF16.self) }.joined(), text)
  }
  func testSyntheticDictation() async throws {
    try await LocalSpeech.prepare()
    let silence = try await LocalSpeech.dictate(Array(repeating: 0, count: 8000))
    XCTAssertEqual(silence, "")
    let path = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString + ".aiff")
    defer { try? FileManager.default.removeItem(at: path) }
    let p = Process()
    p.executableURL = URL(filePath: "/usr/bin/say")
    p.arguments = [
      "-v", "Samantha", "-o", path.path, "Please send the invitation on Friday morning.",
    ]
    try p.run()
    p.waitUntilExit()
    XCTAssertEqual(p.terminationStatus, 0)
    let audio = try AVAudioFile(forReading: path)
    let buffer = AVAudioPCMBuffer(
      pcmFormat: audio.processingFormat, frameCapacity: AVAudioFrameCount(audio.length))!
    try audio.read(into: buffer)
    let text = try await LocalSpeech.dictate(PCM.samples(buffer))
    XCTAssertTrue(text.localizedCaseInsensitiveContains("Friday morning"))
    XCTAssertTrue(text.localizedCaseInsensitiveContains("invitation"))
  }
}
