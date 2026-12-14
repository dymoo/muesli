import AVFoundation
import FluidAudio
import Speech

enum PCM {
  static let mono = AVAudioFormat(standardFormatWithSampleRate: 16000, channels: 1)!

  static func convert(_ input: AVAudioPCMBuffer, to format: AVAudioFormat) throws
    -> AVAudioPCMBuffer
  {
    if input.format == format { return input }
    guard let converter = AVAudioConverter(from: input.format, to: format),
      let out = AVAudioPCMBuffer(
        pcmFormat: format,
        frameCapacity: AVAudioFrameCount(
          ceil(Double(input.frameLength) * format.sampleRate / input.format.sampleRate)) + 32)
    else { throw Problem("Unsupported audio format") }
    converter.primeMethod = .none
    var sent = false
    var error: NSError?
    converter.convert(to: out, error: &error) { _, status in
      status.pointee = sent ? .endOfStream : .haveData
      if sent { return nil }
      sent = true
      return input
    }
    if let error { throw error }
    return out
  }

  static func samples(_ input: AVAudioPCMBuffer) throws -> [Float] {
    let out = try convert(input, to: mono)
    return Array(UnsafeBufferPointer(start: out.floatChannelData![0], count: Int(out.frameLength)))
  }
}

final class Track {
  let remote: Bool
  private let diarizer = SortformerDiarizer(config: .balancedV2_1)
  private var offset = 0.0

  init(remote: Bool) { self.remote = remote }

  func prepare() async throws {
    try await LocalSpeech.prepare()
    let models = try await SortformerModels.loadFromHuggingFace(config: .balancedV2_1)
    diarizer.initialize(models: models)
  }

  func decode(_ samples: [Float], last: Bool) async throws -> [Line] {
    let base = offset
    offset += Double(samples.count) / 16000
    _ = try diarizer.process(samples: samples, sourceSampleRate: 16000)
    if last { _ = try diarizer.finalizeSession() }
    var lines: [Line] = []
    for (relative, word) in try await LocalSpeech.words(samples) {
      let time = base + relative
      let label = speaker(at: time)
      if let previous = lines.last,
        previous.speaker == label || word.allSatisfy({ $0.isPunctuation || $0.isWhitespace })
      {
        lines[lines.count - 1].text += word
      } else {
        lines.append(Line(seconds: time, speaker: label, text: word))
      }
    }
    return lines.filter { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
  }

  private func speaker(at time: Double) -> String {
    var best = Double.infinity
    var index: Int?
    for (key, person) in diarizer.timeline.speakers {
      for part in (person.finalizedSegments + person.tentativeSegments).reversed() {
        let distance = max(Double(part.startTime) - time, time - Double(part.endTime), 0)
        if distance < best {
          best = distance
          index = key
        }
        if Double(part.endTime) < time { break }
      }
    }
    let source = remote ? "Remote" : "Mic"
    guard let index, best < 1.6 else { return source }
    return "\(source) \(index + 1)"
  }
}

enum LocalSpeech {
  static func module() -> SpeechTranscriber {
    SpeechTranscriber(
      locale: Locale(identifier: "en-US"),
      transcriptionOptions: [],
      reportingOptions: [],
      attributeOptions: [.audioTimeRange]
    )
  }

  static func prepare() async throws {
    if let request = try await AssetInventory.assetInstallationRequest(supporting: [module()]) {
      try await request.downloadAndInstall()
    }
  }

  static func words(_ samples: [Float]) async throws -> [(Double, String)] {
    guard samples.contains(where: { abs($0) > 0.001 }) else { return [] }
    let transcriber = module()
    let analyzer = SpeechAnalyzer(modules: [transcriber])
    guard let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [transcriber]),
      let buffer = AVAudioPCMBuffer(
        pcmFormat: PCM.mono, frameCapacity: AVAudioFrameCount(samples.count))
    else { throw Problem("Install US English speech recognition in System Settings.") }
    buffer.frameLength = buffer.frameCapacity
    buffer.floatChannelData![0].update(from: samples, count: samples.count)
    let converted = try PCM.convert(buffer, to: format)
    let input = AsyncStream<AnalyzerInput> { continuation in
      continuation.yield(AnalyzerInput(buffer: converted))
      continuation.finish()
    }
    let results = Task { () throws -> [(Double, String)] in
      var words: [(Double, String)] = []
      for try await result in transcriber.results {
        for run in result.text.runs {
          let time = run.audioTimeRange ?? result.range
          words.append(
            (
              time.start.seconds + time.duration.seconds / 2,
              String(result.text[run.range].characters)
            )
          )
        }
      }
      return words
    }
    _ = try await analyzer.analyzeSequence(input)
    try await analyzer.finalizeAndFinishThroughEndOfInput()
    return try await results.value
  }

  static func dictate(_ samples: [Float]) async throws -> String {
    try await words(samples).map { $0.1 }.joined().trimmingCharacters(in: .whitespacesAndNewlines)
  }
}
