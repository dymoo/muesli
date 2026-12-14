import AVFoundation
import ScreenCaptureKit

protocol AudioCaptureSession: AnyObject {
  var failure: ((Error) -> Void)? { get set }
  func start(emit: @escaping @MainActor ([Line]) -> Void) async throws
  func stop() async
}

final class Capture: NSObject, SCStreamOutput, SCStreamDelegate, AudioCaptureSession {
  private var stream: SCStream?
  private let queue = DispatchQueue(label: "muesli.capture")
  private let input = AsyncStream<(Bool, [Float])>.makeStream()
  private var worker: Task<Void, Never>?
  var failure: ((Error) -> Void)?

  func start(emit: @escaping @MainActor ([Line]) -> Void) async throws {
    guard await AVCaptureDevice.requestAccess(for: .audio) else {
      throw Problem("Allow microphone access in System Settings.")
    }
    let content = try await SCShareableContent.excludingDesktopWindows(
      true, onScreenWindowsOnly: true)
    guard let display = content.displays.first else {
      throw Problem("No display available")
    }
    let mic = Track(remote: false)
    let remote = Track(remote: true)
    try await mic.prepare()
    try await remote.prepare()

    let config = SCStreamConfiguration()
    config.capturesAudio = true
    config.captureMicrophone = true
    config.excludesCurrentProcessAudio = true
    config.sampleRate = 16000
    config.channelCount = 1
    config.width = 2
    config.height = 2
    config.minimumFrameInterval = CMTime(seconds: 1, preferredTimescale: 600)

    let stream = SCStream(
      filter: SCContentFilter(display: display, excludingWindows: []),
      configuration: config,
      delegate: self
    )
    try stream.addStreamOutput(self, type: .audio, sampleHandlerQueue: queue)
    try stream.addStreamOutput(self, type: .microphone, sampleHandlerQueue: queue)
    self.stream = stream
    try await stream.startCapture()

    worker = Task.detached { [weak self, input] in
      var buffers = [[Float](), [Float]()]
      let tracks = [mic, remote]
      do {
        for await (system, values) in input.stream {
          let index = system ? 1 : 0
          buffers[index] += values
          if buffers[index].count >= 128000 {
            let chunk = buffers[index]
            buffers[index] = []
            await emit(try await tracks[index].decode(chunk, last: false))
          }
        }
        for index in 0...1 where !buffers[index].isEmpty {
          await emit(try await tracks[index].decode(buffers[index], last: true))
        }
      } catch {
        self?.failure?(error)
      }
    }
  }

  func stop() async {
    try? await stream?.stopCapture()
    queue.sync { input.continuation.finish() }
    await worker?.value
    worker = nil
    stream = nil
  }

  func stream(_ stream: SCStream, didStopWithError error: Error) {
    failure?(error)
  }

  func stream(
    _ stream: SCStream,
    didOutputSampleBuffer sampleBuffer: CMSampleBuffer,
    of type: SCStreamOutputType
  ) {
    guard sampleBuffer.isValid, let desc = sampleBuffer.formatDescription else { return }
    let format = AVAudioFormat(cmAudioFormatDescription: desc)
    do {
      try sampleBuffer.withAudioBufferList { list, _ in
        guard let pcm = AVAudioPCMBuffer(pcmFormat: format, bufferListNoCopy: list.unsafePointer)
        else { throw Problem("Cannot read audio stream") }
        input.continuation.yield((type == .audio, try PCM.samples(pcm)))
      }
    } catch {
      failure?(error)
    }
  }
}
