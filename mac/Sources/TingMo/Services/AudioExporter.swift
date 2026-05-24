import AVFoundation
import Foundation

enum AudioExportFormat: String, CaseIterable, Identifiable {
  case mp3
  case wav

  var id: String { rawValue }
  var fileExtension: String { rawValue }
  var displayName: String { rawValue.uppercased() }
}

struct ExportOptions {
  var engine: TTSEngine = .sherpa
  var sherpaModel: SherpaModelID = .piperHuayan
  var sherpaSpeakerId: Int = SherpaModelID.piperHuayan.defaultSpeakerId
  var voiceIdentifier: String?
  var rate: Float = SpeechDefaults.defaultRate
  var pitch: Float = 1.0
  var format: AudioExportFormat = .mp3
}

struct ExportProgress {
  var currentIndex: Int
  var total: Int
  var chapterTitle: String
  var outputURL: URL?

  var fraction: Double {
    guard total > 0 else { return 0 }
    return Double(currentIndex) / Double(total)
  }
}

enum AudioExportError: LocalizedError {
  case conversionFailed(String)
  case mp3Unavailable

  var errorDescription: String? {
    switch self {
    case .conversionFailed(let message):
      "音频转换失败：\(message)"
    case .mp3Unavailable:
      "无法导出 MP3。请安装 ffmpeg（brew install ffmpeg），或改用 WAV 格式。"
    }
  }
}

enum AudioExporter {
  private static let chunkLimit = 2500

  static func exportChapter(
    _ chapter: Chapter,
    index: Int,
    to directory: URL,
    options: ExportOptions
  ) async throws -> URL {
    let filename = String(format: "%03d-%@.%@", index + 1, sanitized(chapter.title), options.format.fileExtension)
    let outputURL = directory.appendingPathComponent(filename)

    switch options.engine {
    case .sherpa:
      let tempWAV = FileManager.default.temporaryDirectory
        .appendingPathComponent(UUID().uuidString)
        .appendingPathExtension("wav")
      defer { try? FileManager.default.removeItem(at: tempWAV) }
      try await synthesizeWithSherpa(text: chapter.content, to: tempWAV, options: options)
      try convertAudio(from: tempWAV, to: outputURL, format: options.format)
    case .system:
      let tempURL = FileManager.default.temporaryDirectory
        .appendingPathComponent(UUID().uuidString)
        .appendingPathExtension("caf")
      defer { try? FileManager.default.removeItem(at: tempURL) }
      try await synthesizeWithSystem(text: chapter.content, to: tempURL, options: options)
      try convertAudio(from: tempURL, to: outputURL, format: options.format)
    }
    return outputURL
  }

  static func exportChapters(
    _ chapters: [(index: Int, chapter: Chapter)],
    to directory: URL,
    options: ExportOptions,
    onProgress: @escaping @Sendable (ExportProgress) -> Void
  ) async throws -> [URL] {
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    var outputs: [URL] = []
    let total = chapters.count

    for (offset, item) in chapters.enumerated() {
      try Task.checkCancellation()
      onProgress(ExportProgress(
        currentIndex: offset,
        total: total,
        chapterTitle: item.chapter.title,
        outputURL: nil
      ))
      let url = try await exportChapter(item.chapter, index: item.index, to: directory, options: options)
      outputs.append(url)
      onProgress(ExportProgress(
        currentIndex: offset + 1,
        total: total,
        chapterTitle: item.chapter.title,
        outputURL: url
      ))
    }
    return outputs
  }

  private static func synthesizeWithSherpa(text: String, to outputURL: URL, options: ExportOptions) async throws {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { throw BookImportError.emptyContent }
    try await SherpaTTSService.synthesize(
      text: trimmed,
      to: outputURL,
      model: options.sherpaModel,
      speakerId: options.sherpaSpeakerId,
      speed: SherpaTTSPaths.sherpaSpeed(from: options.rate)
    )
  }

  private static func synthesizeWithSystem(text: String, to outputURL: URL, options: ExportOptions) async throws {
    let chunks = chunkText(text)
    guard !chunks.isEmpty else { throw BookImportError.emptyContent }

    if FileManager.default.fileExists(atPath: outputURL.path) {
      try FileManager.default.removeItem(at: outputURL)
    }

    let synthesizer = AVSpeechSynthesizer()
    var outputFile: AVAudioFile?

    for chunk in chunks {
      try Task.checkCancellation()
      let utterance = makeUtterance(text: chunk, options: options)
      try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
        var finished = false
        synthesizer.write(utterance) { buffer in
          guard let pcmBuffer = buffer as? AVAudioPCMBuffer else { return }
          let doneLength = pcmBuffer.format.commonFormat == .pcmFormatFloat32 ? 1 : 0
          if pcmBuffer.frameLength <= doneLength {
            if !finished {
              finished = true
              continuation.resume()
            }
            return
          }
          do {
            if outputFile == nil {
              outputFile = try AVAudioFile(
                forWriting: outputURL,
                settings: pcmBuffer.format.settings,
                commonFormat: pcmBuffer.format.commonFormat,
                interleaved: false
              )
            }
            try outputFile?.write(from: pcmBuffer)
          } catch {
            if !finished {
              finished = true
              continuation.resume(throwing: error)
            }
          }
        }
      }
    }
    outputFile = nil
  }

  private static func convertAudio(from source: URL, to destination: URL, format: AudioExportFormat) throws {
    if FileManager.default.fileExists(atPath: destination.path) {
      try FileManager.default.removeItem(at: destination)
    }

    switch format {
    case .wav:
      try runConverter(
        executable: "/usr/bin/afconvert",
        arguments: ["-f", "WAVE", "-d", "LEI16", source.path, destination.path]
      )
    case .mp3:
      do {
        try runConverter(
          executable: "/usr/bin/afconvert",
          arguments: ["-f", "MPG3", "-d", ".mp3@128000", source.path, destination.path]
        )
      } catch {
        guard let ffmpeg = locateFFmpeg() else { throw AudioExportError.mp3Unavailable }
        try runConverter(
          executable: ffmpeg,
          arguments: ["-y", "-i", source.path, "-codec:a", "libmp3lame", "-b:a", "128k", destination.path]
        )
      }
    }
  }

  private static func runConverter(executable: String, arguments: [String]) throws {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: executable)
    process.arguments = arguments
    let stderr = Pipe()
    process.standardError = stderr
    process.standardOutput = FileHandle.nullDevice
    try process.run()
    process.waitUntilExit()

    guard process.terminationStatus == 0 else {
      let message = String(data: stderr.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?
        .trimmingCharacters(in: .whitespacesAndNewlines) ?? "未知错误"
      throw AudioExportError.conversionFailed(message)
    }
  }

  private static func locateFFmpeg() -> String? {
    let candidates = [
      "/opt/homebrew/bin/ffmpeg",
      "/usr/local/bin/ffmpeg",
      "/usr/bin/ffmpeg",
    ]
    if let found = candidates.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) {
      return found
    }

    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/which")
    process.arguments = ["ffmpeg"]
    let pipe = Pipe()
    process.standardOutput = pipe
    try? process.run()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else { return nil }
    let output = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?
      .trimmingCharacters(in: .whitespacesAndNewlines)
    guard let output, !output.isEmpty, FileManager.default.isExecutableFile(atPath: output) else { return nil }
    return output
  }

  private static func makeUtterance(text: String, options: ExportOptions) -> AVSpeechUtterance {
    let utterance = AVSpeechUtterance(string: text)
    if let id = options.voiceIdentifier,
       let voice = AVSpeechSynthesisVoice(identifier: id) {
      utterance.voice = voice
    } else {
      utterance.voice = AVSpeechSynthesisVoice(language: "zh-CN")
    }
    utterance.rate = options.rate
    utterance.pitchMultiplier = options.pitch
    return utterance
  }

  private static func chunkText(_ text: String) -> [String] {
    let paragraphs = text
      .components(separatedBy: .newlines)
      .map { $0.trimmingCharacters(in: .whitespaces) }
      .filter { !$0.isEmpty }

    var chunks: [String] = []
    var current = ""
    for paragraph in paragraphs {
      if current.count + paragraph.count + 1 > chunkLimit {
        if !current.isEmpty { chunks.append(current) }
        if paragraph.count > chunkLimit {
          var start = paragraph.startIndex
          while start < paragraph.endIndex {
            let end = paragraph.index(start, offsetBy: chunkLimit, limitedBy: paragraph.endIndex) ?? paragraph.endIndex
            chunks.append(String(paragraph[start ..< end]))
            start = end
          }
          current = ""
        } else {
          current = paragraph
        }
      } else {
        current = current.isEmpty ? paragraph : current + "\n" + paragraph
      }
    }
    if !current.isEmpty { chunks.append(current) }
    return chunks
  }

  private static func sanitized(_ title: String) -> String {
    let invalid = CharacterSet(charactersIn: "/\\:?*\"<>|")
    let cleaned = title.components(separatedBy: invalid).joined(separator: "-")
      .trimmingCharacters(in: .whitespacesAndNewlines)
    let limited = String(cleaned.prefix(60))
    return limited.isEmpty ? "chapter" : limited
  }
}
