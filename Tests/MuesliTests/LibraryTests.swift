import AppKit
import XCTest

@testable import Muesli

final class LibraryTests: XCTestCase {
  func testConsentEditsAndRecovery() throws {
    var lib = Library()
    var m = Meeting(title: "Private")
    m.lines = [Line(seconds: 4, speaker: "Remote 1", text: "Green", image: "private.jpg")]
    lib.update(m)
    XCTAssertTrue(lib.pending.isEmpty)
    m.synced = true
    lib.update(m)
    XCTAssertTrue(lib.pending.allSatisfy { $0.piece?.image == nil })
    let revision = lib.sequence
    m.notes = "first"
    lib.update(m)
    m.notes = "second"
    lib.update(m)
    let saved = try JSONEncoder().encode(lib)
    lib = try JSONDecoder().decode(Library.self, from: saved)
    XCTAssertEqual(lib.pending.filter { $0.piece?.id == "notes" }.count, 1)
    XCTAssertEqual(lib.pending.last?.piece?.body, "second")
    XCTAssertGreaterThan(lib.sequence, revision)
    lib.delete(m)
    XCTAssertEqual(lib.pending.count, 1)
    XCTAssertNil(lib.pending[0].piece)
    XCTAssertFalse(String(decoding: try JSONEncoder().encode(lib), as: UTF8.self).contains("Green"))
  }
  func testImportAndBatch() throws {
    let lines = Transcript.parse("[00:04] Ada: Budget is 450\n[01:03:00] Lee: Confirmed")
    XCTAssertEqual(lines.map(\.seconds), [4, 3780])
    XCTAssertEqual(lines[0].speaker, "Ada")
    var m = Meeting(title: "Budget")
    m.lines = lines
    let data = try Gufo.rows(m)
    XCTAssertTrue(String(decoding: data, as: UTF8.self).contains("Budget is 450"))
    let response = Data(
      #"{"custom_id":"test-0","response":{"body":{"choices":[{"message":{"content":"Budget approved"}}]}}}"#
        .utf8)
    XCTAssertEqual(try Gufo.parse(response, meeting: "test"), "Budget approved")
    XCTAssertThrowsError(try Gufo.parse(response, meeting: "another"))
  }
  func testOCR() throws {
    let rep = NSBitmapImageRep(
      bitmapDataPlanes: nil, pixelsWide: 800, pixelsHigh: 180, bitsPerSample: 8, samplesPerPixel: 4,
      hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSColor.white.setFill()
    NSRect(x: 0, y: 0, width: 800, height: 180).fill()
    ("COBALT FRIDAY" as NSString).draw(
      at: NSPoint(x: 50, y: 60),
      withAttributes: [.font: NSFont.systemFont(ofSize: 54), .foregroundColor: NSColor.black])
    NSGraphicsContext.restoreGraphicsState()
    let (jpeg, text) = try Browser.recognize(rep.cgImage!)
    XCTAssertGreaterThan(jpeg.count, 500)
    XCTAssertTrue(text.contains("FRIDAY"))
  }
  func testEmbedding() throws {
    let v = try Cloud.embedding("Launch Friday")
    XCTAssertEqual(v.count, 512)
    XCTAssertTrue(v.contains { $0 != 0 })
  }
}

extension LibraryTests {
  func testLocalMemoryRequiresTwoSourcesAndHonorsDismissal() {
    var a = Meeting(title: "Review")
    var b = Meeting(title: "Standup")
    a.notes = "Cobalt Cobalt"
    b.notes = "Cobalt budget"
    var memory = LocalMemory()
    memory.rebuild([a])
    XCTAssertTrue(memory.topics.isEmpty)
    memory.rebuild([a, b])
    XCTAssertEqual(memory.evidence([a, b]).count, 2)
    memory.hidden.insert("cobalt")
    memory.rebuild([a, b])
    XCTAssertTrue(memory.topics.isEmpty)
  }
}

extension LibraryTests {
  func testSemanticRetrievalWithNoSharedKeywords() {
    let hits = Retrieval.rank(
      "We need to hire more developers",
      documents: [
        "The physician treated a patient.", "Recruiting engineers is our top priority.",
        "A garden needs water.",
      ],
      limit: 1)
    XCTAssertEqual(hits.first?.index, 1)
    XCTAssertEqual(hits.first?.excerpt, "Recruiting engineers is our top priority.")
  }
}
