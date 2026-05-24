import Foundation

enum SherpaTTSError: LocalizedError {
  case pythonNotFound
  case scriptNotFound
  case modelUnavailable(String)
  case synthesisFailed(String)

  var errorDescription: String? {
    switch self {
    case .pythonNotFound:
      "未找到 Python。请安装 miniforge3 或确保 python3 可用。"
    case .scriptNotFound:
      "未找到 sherpa_tts.py 脚本。"
    case .modelUnavailable(let name):
      "模型未下载或不可用：\(name)"
    case .synthesisFailed(let message):
      "Sherpa TTS 合成失败：\(message)"
    }
  }
}

enum SherpaTTSService {
  static func loadModels() async throws -> [SherpaModelInfo] {
    let output = try await runScript(arguments: ["--list-models"])
    guard let data = output.data(using: .utf8) else { return [] }
    struct RawModel: Codable {
      let id: String
      let name: String
      let available: Bool
      let speakers: [SherpaSpeaker]
    }
    let raw = try JSONDecoder().decode([RawModel].self, from: data)
    return raw.compactMap { item in
      guard let modelId = SherpaModelID(rawValue: item.id) else { return nil }
      return SherpaModelInfo(
        id: modelId,
        name: item.name,
        available: item.available,
        speakers: item.speakers
      )
    }
  }

  static func synthesize(
    text: String,
    to outputURL: URL,
    model: SherpaModelID,
    speakerId: Int,
    speed: Float
  ) async throws {
    let models = try await loadModels()
    guard let info = models.first(where: { $0.id == model }), info.available else {
      throw SherpaTTSError.modelUnavailable(model.displayName)
    }

    let tempText = FileManager.default.temporaryDirectory
      .appendingPathComponent(UUID().uuidString)
      .appendingPathExtension("txt")
    defer { try? FileManager.default.removeItem(at: tempText) }
    try text.write(to: tempText, atomically: true, encoding: .utf8)

    if FileManager.default.fileExists(atPath: outputURL.path) {
      try FileManager.default.removeItem(at: outputURL)
    }

    _ = try await runScript(
      arguments: [
        "--model", model.rawValue,
        "--text-file", tempText.path,
        "--output", outputURL.path,
        "--speed", String(format: "%.2f", speed),
        "--speaker-id", String(speakerId),
      ]
    )
    if !FileManager.default.fileExists(atPath: outputURL.path) {
      throw SherpaTTSError.synthesisFailed("未生成音频文件")
    }
  }

  private static func runScript(arguments: [String]) async throws -> String {
    guard let python = locatePython() else { throw SherpaTTSError.pythonNotFound }
    guard let script = SherpaTTSPaths.scriptURL() else { throw SherpaTTSError.scriptNotFound }

    return try await withCheckedThrowingContinuation { continuation in
      DispatchQueue.global(qos: .userInitiated).async {
        do {
          let process = Process()
          process.executableURL = URL(fileURLWithPath: python)
          process.arguments = [script.path] + arguments + [
            "--model-root", SherpaTTSPaths.modelRoot.path,
          ]
          process.environment = ProcessInfo.processInfo.environment.merging([
            "PYTHONUNBUFFERED": "1",
          ]) { _, new in new }

          let stdout = Pipe()
          let stderr = Pipe()
          process.standardOutput = stdout
          process.standardError = stderr
          try process.run()
          process.waitUntilExit()

          let errText = String(
            data: stderr.fileHandleForReading.readDataToEndOfFile(),
            encoding: .utf8
          )?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

          guard process.terminationStatus == 0 else {
            continuation.resume(throwing: SherpaTTSError.synthesisFailed(
              errText.isEmpty ? "进程退出码 \(process.terminationStatus)" : errText
            ))
            return
          }

          let outText = String(
            data: stdout.fileHandleForReading.readDataToEndOfFile(),
            encoding: .utf8
          )?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
          continuation.resume(returning: outText.isEmpty ? errText : outText)
        } catch {
          continuation.resume(throwing: error)
        }
      }
    }
  }

  private static func locatePython() -> String? {
    let candidates = [
      "/Users/kuyuzhiqi/miniforge3/bin/python3",
      "/opt/homebrew/bin/python3",
      "/usr/local/bin/python3",
      "/usr/bin/python3",
    ]
    if let found = candidates.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) {
      return found
    }

    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/which")
    process.arguments = ["python3"]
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
}
