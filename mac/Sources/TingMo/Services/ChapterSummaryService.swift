import Foundation

struct AISettings: Codable, Equatable {
  var apiKey = ""
  var baseURL = "https://api.openai.com/v1"
  var model = "gpt-4o-mini"
}

struct ChapterSummaryProgress {
  var currentIndex: Int
  var total: Int
  var chapterTitle: String

  var fraction: Double {
    guard total > 0 else { return 0 }
    return Double(currentIndex) / Double(total)
  }
}

enum ChapterSummaryError: LocalizedError {
  case missingAPIKey
  case invalidEndpoint
  case requestFailed(String)
  case invalidResponse

  var errorDescription: String? {
    switch self {
    case .missingAPIKey:
      return "请先填写 AI API Key"
    case .invalidEndpoint:
      return "AI 接口地址无效"
    case .requestFailed(let message):
      return "AI 生成失败：\(message)"
    case .invalidResponse:
      return "AI 返回内容格式无效"
    }
  }
}

enum ChapterSummaryService {
  private static let maxInputCharacters = 5000
  private static let secondsPerLine = 8

  static func generateLRC(
    book: Book,
    chapters: [(index: Int, chapter: Chapter)],
    to directory: URL,
    settings: AISettings,
    onProgress: @escaping @Sendable (ChapterSummaryProgress) -> Void
  ) async throws -> URL {
    guard !settings.apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
      throw ChapterSummaryError.missingAPIKey
    }

    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    var lines = [
      "[ti:\(escapeLRC(book.title)) 章节简介]",
      "[ar:\(escapeLRC(book.author))]",
      "[by:TingMo]",
      "[offset:0]",
      "",
    ]

    for (offset, item) in chapters.enumerated() {
      try Task.checkCancellation()
      onProgress(ChapterSummaryProgress(
        currentIndex: offset,
        total: chapters.count,
        chapterTitle: item.chapter.title
      ))
      let summary = try await summarize(chapter: item.chapter, book: book, settings: settings)
      let timestamp = lrcTimestamp(for: offset * secondsPerLine)
      lines.append("[\(timestamp)]第 \(item.index + 1) 章 \(escapeLRC(item.chapter.title))：\(escapeLRC(summary))")
      onProgress(ChapterSummaryProgress(
        currentIndex: offset + 1,
        total: chapters.count,
        chapterTitle: item.chapter.title
      ))
    }

    let outputURL = directory
      .appendingPathComponent("\(sanitized(book.title))-章节简介")
      .appendingPathExtension("lrc")
    try lines.joined(separator: "\n").write(to: outputURL, atomically: true, encoding: .utf8)
    return outputURL
  }

  private static func summarize(chapter: Chapter, book: Book, settings: AISettings) async throws -> String {
    guard let endpoint = endpointURL(from: settings.baseURL) else {
      throw ChapterSummaryError.invalidEndpoint
    }

    var request = URLRequest(url: endpoint)
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.setValue("Bearer \(settings.apiKey)", forHTTPHeaderField: "Authorization")

    let content = String(chapter.content.prefix(maxInputCharacters))
    let body = ChatRequest(
      model: settings.model.trimmingCharacters(in: .whitespacesAndNewlines),
      messages: [
        ChatMessage(
          role: "system",
          content: "你是中文小说和长文本内容编辑。请为章节生成一句简短内容简介，最多 45 个中文字，不剧透关键反转，不使用项目符号。"
        ),
        ChatMessage(
          role: "user",
          content: """
          书名：\(book.title)
          作者：\(book.author)
          章节：\(chapter.title)

          正文：
          \(content)
          """
        ),
      ],
      temperature: 0.2
    )
    request.httpBody = try JSONEncoder().encode(body)

    let (data, response) = try await URLSession.shared.data(for: request)
    if let http = response as? HTTPURLResponse, !(200 ..< 300).contains(http.statusCode) {
      let message = parseErrorMessage(from: data) ?? "HTTP \(http.statusCode)"
      throw ChapterSummaryError.requestFailed(message)
    }

    let decoded = try JSONDecoder().decode(ChatResponse.self, from: data)
    guard let summary = decoded.choices.first?.message.content.trimmingCharacters(in: .whitespacesAndNewlines),
          !summary.isEmpty
    else {
      throw ChapterSummaryError.invalidResponse
    }
    return normalize(summary)
  }

  private static func endpointURL(from baseURL: String) -> URL? {
    let trimmed = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
      .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    guard !trimmed.isEmpty else { return nil }
    if trimmed.hasSuffix("/chat/completions") {
      return URL(string: trimmed)
    }
    return URL(string: "\(trimmed)/chat/completions")
  }

  private static func lrcTimestamp(for seconds: Int) -> String {
    let minutes = seconds / 60
    let remainingSeconds = seconds % 60
    return String(format: "%02d:%02d.00", minutes, remainingSeconds)
  }

  private static func normalize(_ text: String) -> String {
    let oneLine = text
      .components(separatedBy: .newlines)
      .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
      .filter { !$0.isEmpty }
      .joined(separator: " ")
    return String(oneLine.prefix(80))
  }

  private static func escapeLRC(_ text: String) -> String {
    text.replacingOccurrences(of: "\n", with: " ")
      .replacingOccurrences(of: "\r", with: " ")
      .replacingOccurrences(of: "[", with: "【")
      .replacingOccurrences(of: "]", with: "】")
  }

  private static func sanitized(_ title: String) -> String {
    let invalid = CharacterSet(charactersIn: "/\\:?*\"<>|")
    let cleaned = title.components(separatedBy: invalid).joined(separator: "-")
      .trimmingCharacters(in: .whitespacesAndNewlines)
    return cleaned.isEmpty ? "book" : cleaned
  }

  private static func parseErrorMessage(from data: Data) -> String? {
    guard let decoded = try? JSONDecoder().decode(ErrorResponse.self, from: data) else { return nil }
    return decoded.error.message
  }
}

private struct ChatRequest: Encodable {
  var model: String
  var messages: [ChatMessage]
  var temperature: Double
}

private struct ChatMessage: Codable {
  var role: String
  var content: String
}

private struct ChatResponse: Decodable {
  var choices: [Choice]

  struct Choice: Decodable {
    var message: ChatMessage
  }
}

private struct ErrorResponse: Decodable {
  var error: APIError

  struct APIError: Decodable {
    var message: String
  }
}
