import AVFoundation
import Foundation

enum Transcript {
  static func parse(_ text: String) -> [Line] {
    var time = 0.0
    return text.split(separator: "\n").flatMap { raw -> [Line] in
      var line = String(raw).trimmingCharacters(in: .whitespaces)
      if let range = line.range(
        of: #"^\[?(?:\d{1,2}:)?\d{1,2}:\d{2}\]?"#, options: .regularExpression)
      {
        time = line[range]
          .trimmingCharacters(in: CharacterSet(charactersIn: "[]"))
          .split(separator: ":")
          .reduce(0) { $0 * 60 + (Double($1) ?? 0) }
        line = String(line[range.upperBound...]).trimmingCharacters(in: .whitespaces)
      }
      var speaker = "Imported"
      if let colon = line.firstIndex(of: ":"), line[..<colon].count < 60 {
        speaker = String(line[..<colon])
        line = String(line[line.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
      }
      var result = [Line]()
      while !line.isEmpty {
        let part = line.prefix(800)
        result.append(Line(seconds: time, speaker: speaker, text: String(part)))
        line.removeFirst(part.count)
      }
      return result
    }
  }
}

enum AudioImport {
  static func run(_ url: URL, emit: @escaping @MainActor ([Line]) -> Void) async throws {
    let file = try AVAudioFile(forReading: url)
    let track = Track(remote: true)
    try await track.prepare()
    let size = AVAudioFrameCount(file.processingFormat.sampleRate * 8)
    guard let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: size)
    else {
      throw Problem("Unsupported audio file")
    }
    while file.framePosition < file.length {
      try file.read(into: buffer, frameCount: size)
      guard buffer.frameLength > 0 else { break }
      await emit(
        try await track.decode(PCM.samples(buffer), last: file.framePosition >= file.length))
    }
  }
}
