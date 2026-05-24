import Foundation

enum TTSEngine: String, CaseIterable, Identifiable {
  case sherpa
  case system

  var id: String { rawValue }

  var displayName: String {
    switch self {
    case .sherpa: "本地 Sherpa 模型"
    case .system: "macOS 系统语音"
    }
  }
}

enum SherpaModelID: String, CaseIterable, Identifiable, Codable {
  case piperHuayan = "piper-huayan"
  case kokoro = "kokoro"
  case matchaZhBaker = "matcha-zh-baker"

  var id: String { rawValue }

  var displayName: String {
    switch self {
    case .piperHuayan: "Piper 华研女声"
    case .kokoro: "Kokoro 多语言"
    case .matchaZhBaker: "Matcha 中文女声"
    }
  }

  var defaultSpeakerId: Int {
    switch self {
    case .piperHuayan, .matchaZhBaker: 0
    case .kokoro: 47
    }
  }

  static var defaultModel: SherpaModelID { .piperHuayan }
}

struct SherpaSpeaker: Identifiable, Hashable, Codable {
  let id: Int
  let name: String
}

struct SherpaModelInfo: Identifiable, Hashable {
  let id: SherpaModelID
  let name: String
  let available: Bool
  let speakers: [SherpaSpeaker]
}

enum SherpaTTSPaths {
  static let modelRoot = FileManager.default.homeDirectoryForCurrentUser
    .appendingPathComponent("Documents/Models/sherpa-tts", isDirectory: true)

  static func scriptURL() -> URL? {
    let candidates = [
      URL(fileURLWithPath: "/Users/kuyuzhiqi/Documents/Workspace/TingMo/mac/Scripts/sherpa_tts.py"),
      Bundle.main.url(forResource: "sherpa_tts", withExtension: "py"),
      URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        .appendingPathComponent("Scripts/sherpa_tts.py"),
    ]
    return candidates.first { url in
      guard let url else { return false }
      return FileManager.default.isReadableFile(atPath: url.path)
    } ?? nil
  }

  static func sherpaSpeed(from rate: Float) -> Float {
    min(max(0.6 + rate, 0.5), 2.0)
  }
}
