import Foundation

enum TxtParser {
  private static let chapterPatterns: [String] = [
    #"(?m)^\s*(第[一二三四五六七八九十百千万零〇0-9]+[章节回卷集部][^\n]{0,50})\s*$"#,
    #"(?m)^\s*(Chapter\s+\d+[^\n]*)\s*$"#,
    #"(?m)^\s*(CHAPTER\s+\d+[^\n]*)\s*$"#,
    #"(?m)^\s*(序章|序言|前言|楔子|引子|尾声|后记|番外[^\n]*)\s*$"#,
  ]

  static func parse(url: URL) throws -> Book {
    let data = try Data(contentsOf: url)
    let text = decodeText(from: data)
    guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
      throw BookImportError.emptyContent
    }

    let title = url.deletingPathExtension().lastPathComponent
    let chapters = splitChapters(from: text)

    return Book(
      id: stableId(for: url),
      title: title,
      author: "未知",
      category: .other,
      description: "从 TXT 导入",
      chapters: chapters,
      sourcePath: url.path
    )
  }

  private static func decodeText(from data: Data) -> String {
    if let utf8 = String(data: data, encoding: .utf8), !utf8.isEmpty {
      return utf8
    }
    let gb18030 = String.Encoding(
      rawValue: CFStringConvertEncodingToNSStringEncoding(
        CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)
      )
    )
    if let gb = String(data: data, encoding: gb18030), !gb.isEmpty {
      return gb
    }
    return String(decoding: data, as: UTF8.self)
  }

  private static func splitChapters(from text: String) -> [Chapter] {
    let normalized = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
    let pattern = chapterPatterns.joined(separator: "|")
    guard let regex = try? NSRegularExpression(pattern: pattern) else {
      return [Chapter(id: "1", title: "全文", content: normalized)]
    }

    let nsText = normalized as NSString
    let matches = regex.matches(in: normalized, range: NSRange(location: 0, length: nsText.length))
    guard !matches.isEmpty else {
      return [Chapter(id: "1", title: "全文", content: normalized)]
    }

    var parsed: [(title: String, body: String, titleRange: NSRange)] = []
    for (index, match) in matches.enumerated() {
      let title = nsText.substring(with: match.range).trimmingCharacters(in: .whitespacesAndNewlines)
      let contentStart = match.range.location + match.range.length
      let contentEnd: Int
      if index + 1 < matches.count {
        contentEnd = matches[index + 1].range.location
      } else {
        contentEnd = nsText.length
      }
      let body = nsText.substring(with: NSRange(location: contentStart, length: contentEnd - contentStart))
        .trimmingCharacters(in: .whitespacesAndNewlines)
      guard !body.isEmpty else { continue }
      parsed.append((title: title, body: body, titleRange: match.range))
    }

    guard let firstChapter = parsed.first else {
      return [Chapter(id: "1", title: "全文", content: normalized)]
    }

    var chapters: [Chapter] = []
    let leadingText = nsText.substring(with: NSRange(location: 0, length: firstChapter.titleRange.location))
      .trimmingCharacters(in: .whitespacesAndNewlines)
    if !leadingText.isEmpty {
      chapters.append(Chapter(id: "ch-1", title: "开篇与目录", content: leadingText))
    }

    for item in parsed {
      chapters.append(Chapter(id: "ch-\(chapters.count + 1)", title: item.title, content: item.body))
    }

    return chapters
  }

  private static func stableId(for url: URL) -> String {
    "txt-\(url.lastPathComponent)-\(url.fileSize ?? 0)"
  }
}

private extension URL {
  var fileSize: Int? {
    (try? resourceValues(forKeys: [.fileSizeKey]))?.fileSize
  }
}
