import AVFoundation
import XCTest

@testable import Muesli

final class AudioTests: XCTestCase {
  func testSyntheticCall() async throws {
    let track = Track(remote: true)
    try await track.prepare()
    var samples: [Float] = []
    for (voice, words) in [
      (
        "Samantha",
        "The design team will deliver the first prototype on Friday. We have finished the sketches."
      ),
      (
        "Daniel",
        "Thank you for the update. I will arrange another meeting with the engineers next week."
      ), ("Samantha", "That sounds wonderful. Please send the invitation to the design team."),
    ] {
      let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString + ".aiff")
      defer { try? FileManager.default.removeItem(at: file) }
      let p = Process()
      p.executableURL = URL(filePath: "/usr/bin/say")
      p.arguments = ["-v", voice, "-o", file.path, words]
      try p.run()
      p.waitUntilExit()
      XCTAssertEqual(p.terminationStatus, 0)
      let audio = try AVAudioFile(forReading: file)
      let buffer = AVAudioPCMBuffer(
        pcmFormat: audio.processingFormat, frameCapacity: AVAudioFrameCount(audio.length))!
      try audio.read(into: buffer)
      samples += try PCM.samples(buffer)
      samples += Array(repeating: 0, count: 12000)
    }
    var lines: [Line] = []
    for start in stride(from: 0, to: samples.count, by: 128000) {
      lines += try await track.decode(
        Array(samples[start..<min(start + 128000, samples.count)]),
        last: start + 128000 >= samples.count)
    }
    print(lines.map { "\($0.speaker) \($0.text)" })
    XCTAssertGreaterThanOrEqual(
      Set(lines.map(\.speaker).filter { $0.hasPrefix("Remote ") }).count, 2)
    XCTAssertTrue(lines.contains { $0.text.lowercased().contains("friday") })
  }
}
