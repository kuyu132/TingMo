import Foundation

enum EpubParser {
  static func parse(url: URL) throws -> Book {
    let tempDir = FileManager.default.temporaryDirectory
      .appendingPathComponent("tingmo-epub-\(UUID().uuidString)", isDirectory: true)
    defer { try? FileManager.default.removeItem(at: tempDir) }

    try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    try unzip(epub: url, to: tempDir)

    let opfURL = try locateOPF(in: tempDir)
    let opfDir = opfURL.deletingLastPathComponent()
    let package = try OPFParser.parse(url: opfURL)
    let navTitles = try loadNavTitles(package: package, opfDir: opfDir)

    var chapters: [Chapter] = []
    var leadingTexts: [String] = []
    for (index, itemRef) in package.spine.enumerated() {
      guard let item = package.manifest[itemRef] else { continue }
      let mediaType = item.mediaType.lowercased()
      guard mediaType.contains("html") || mediaType.contains("xml") else { continue }

      let fileURL = opfDir.appendingPathComponent(item.href)
      guard FileManager.default.fileExists(atPath: fileURL.path) else { continue }
      let html = try String(contentsOf: fileURL, encoding: .utf8)
      let text = HTMLTextExtractor.plainText(from: html)
      guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { continue }

      if item.id.lowercased().contains("nav") || item.href.lowercased().contains("toc") {
        if chapters.isEmpty {
          leadingTexts.append(text)
        }
        continue
      }

      let title = navTitles[item.id]
        ?? HTMLTextExtractor.firstHeading(from: html)
        ?? "第 \(index + 1) 章"
      if chapters.isEmpty, navTitles[item.id] == nil, !looksLikeChapterTitle(title) {
        leadingTexts.append(text)
        continue
      }
      chapters.append(Chapter(id: "ch-\(index + 1)", title: title, content: text))
    }

    guard !chapters.isEmpty else {
      if leadingTexts.isEmpty {
        throw BookImportError.emptyContent
      }
      chapters = [
        Chapter(id: "ch-1", title: "开篇与目录", content: leadingTexts.joined(separator: "\n\n")),
      ]
      return Book(
        id: "epub-\(url.lastPathComponent)-\(url.fileSize ?? 0)",
        title: package.title ?? url.deletingPathExtension().lastPathComponent,
        author: package.author ?? "未知",
        category: .other,
        description: "从 EPUB 导入",
        chapters: chapters,
        sourcePath: url.path
      )
    }

    if !leadingTexts.isEmpty {
      chapters.insert(
        Chapter(id: "ch-0", title: "开篇与目录", content: leadingTexts.joined(separator: "\n\n")),
        at: 0
      )
    }

    return Book(
      id: "epub-\(url.lastPathComponent)-\(url.fileSize ?? 0)",
      title: package.title ?? url.deletingPathExtension().lastPathComponent,
      author: package.author ?? "未知",
      category: .other,
      description: "从 EPUB 导入",
      chapters: chapters,
      sourcePath: url.path
    )
  }

  private static func looksLikeChapterTitle(_ title: String) -> Bool {
    let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
    let patterns = [
      #"^第[一二三四五六七八九十百千万零〇0-9]+[章节回卷集部]"#,
      #"^(Chapter|CHAPTER)\s+\d+"#,
      #"^(序章|序言|前言|楔子|引子|尾声|后记|番外)"#,
    ]
    return patterns.contains { pattern in
      trimmed.range(of: pattern, options: .regularExpression) != nil
    }
  }

  private static func unzip(epub url: URL, to destination: URL) throws {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
    process.arguments = ["-q", url.path, "-d", destination.path]
    let pipe = Pipe()
    process.standardError = pipe
    try process.run()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else {
      throw BookImportError.invalidEpub
    }
  }

  private static func locateOPF(in root: URL) throws -> URL {
    let containerURL = root.appendingPathComponent("META-INF/container.xml")
    if FileManager.default.fileExists(atPath: containerURL.path) {
      let xml = try String(contentsOf: containerURL, encoding: .utf8)
      if let path = XMLHelper.firstAttribute(named: "full-path", in: xml, tag: "rootfile") {
        return root.appendingPathComponent(path)
      }
    }
    if let found = findFile(namedSuffix: ".opf", in: root) {
      return found
    }
    throw BookImportError.invalidEpub
  }

  private static func findFile(namedSuffix suffix: String, in root: URL) -> URL? {
    guard let enumerator = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil) else {
      return nil
    }
    for case let fileURL as URL in enumerator where fileURL.pathExtension.lowercased() == "opf" {
      return fileURL
    }
    return nil
  }

  private static func loadNavTitles(package: OPFPackage, opfDir: URL) throws -> [String: String] {
    var titles: [String: String] = [:]
    if let navItem = package.manifest.values.first(where: { $0.properties?.contains("nav") == true }) {
      let navURL = opfDir.appendingPathComponent(navItem.href)
      if let html = try? String(contentsOf: navURL, encoding: .utf8) {
        titles.merge(parseNavHTML(html)) { _, new in new }
      }
    }
    if let ncxItem = package.manifest.values.first(where: { $0.mediaType.contains("ncx") }) {
      let ncxURL = opfDir.appendingPathComponent(ncxItem.href)
      if let xml = try? String(contentsOf: ncxURL, encoding: .utf8) {
        titles.merge(parseNCX(xml)) { _, new in new }
      }
    }
    return titles
  }

  private static func parseNavHTML(_ html: String) -> [String: String] {
    var result: [String: String] = [:]
    let pattern = #"<a[^>]*href="([^"]+)"[^>]*>([^<]+)</a>"#
    guard let regex = try? NSRegularExpression(pattern: pattern) else { return result }
    let nsHTML = html as NSString
    for match in regex.matches(in: html, range: NSRange(location: 0, length: nsHTML.length)) {
      let href = nsHTML.substring(with: match.range(at: 1)).components(separatedBy: "#").first ?? ""
      let title = HTMLTextExtractor.decodeEntities(nsHTML.substring(with: match.range(at: 2)))
      let id = pathBaseName(href)
      if !title.isEmpty, !id.isEmpty {
        result[id] = title
      }
    }
    return result
  }

  private static func parseNCX(_ xml: String) -> [String: String] {
    var result: [String: String] = [:]
    let pattern = #"<navPoint[^>]*>.*?<text>([^<]+)</text>.*?<content[^>]*src="([^"]+)"#
    guard let regex = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators]) else {
      return result
    }
    let nsXML = xml as NSString
    for match in regex.matches(in: xml, range: NSRange(location: 0, length: nsXML.length)) {
      let title = HTMLTextExtractor.decodeEntities(nsXML.substring(with: match.range(at: 1)))
      let href = nsXML.substring(with: match.range(at: 2)).components(separatedBy: "#").first ?? ""
      let id = pathBaseName(href)
      if !title.isEmpty, !id.isEmpty {
        result[id] = title
      }
    }
    return result
  }
}

private struct OPFManifestItem {
  var id: String
  var href: String
  var mediaType: String
  var properties: String?
}

private struct OPFPackage {
  var title: String?
  var author: String?
  var manifest: [String: OPFManifestItem]
  var spine: [String]
}

private enum OPFParser {
  static func parse(url: URL) throws -> OPFPackage {
    let xml = try String(contentsOf: url, encoding: .utf8)
    var title: String?
    var author: String?
    var manifest: [String: OPFManifestItem] = [:]
    var spine: [String] = []

    for itemXML in XMLHelper.allTags(named: "item", in: xml) {
      guard let id = XMLHelper.attribute(named: "id", in: itemXML),
            let href = XMLHelper.attribute(named: "href", in: itemXML),
            let mediaType = XMLHelper.attribute(named: "media-type", in: itemXML)
      else { continue }
      manifest[id] = OPFManifestItem(
        id: id,
        href: href,
        mediaType: mediaType,
        properties: XMLHelper.attribute(named: "properties", in: itemXML)
      )
    }

    for refXML in XMLHelper.allTags(named: "itemref", in: xml) {
      if let idref = XMLHelper.attribute(named: "idref", in: refXML) {
        spine.append(idref)
      }
    }

    if let titleTag = XMLHelper.firstTagContent(named: "dc:title", in: xml)
      ?? XMLHelper.firstTagContent(named: "title", in: xml) {
      title = HTMLTextExtractor.decodeEntities(titleTag)
    }
    if let authorTag = XMLHelper.firstTagContent(named: "dc:creator", in: xml)
      ?? XMLHelper.firstTagContent(named: "creator", in: xml) {
      author = HTMLTextExtractor.decodeEntities(authorTag)
    }

    return OPFPackage(title: title, author: author, manifest: manifest, spine: spine)
  }
}

private enum HTMLTextExtractor {
  static func plainText(from html: String) -> String {
    var text = html
    text = text.replacingOccurrences(of: "(?s)<script.*?</script>", with: "", options: .regularExpression)
    text = text.replacingOccurrences(of: "(?s)<style.*?</style>", with: "", options: .regularExpression)
    text = text.replacingOccurrences(of: "<(br|BR)\\s*/?>", with: "\n", options: .regularExpression)
    text = text.replacingOccurrences(of: "</(p|div|h1|h2|h3|h4|li|tr)>", with: "\n", options: .regularExpression)
    text = text.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
    text = decodeEntities(text)
    return text
      .components(separatedBy: .newlines)
      .map { $0.trimmingCharacters(in: .whitespaces) }
      .filter { !$0.isEmpty }
      .joined(separator: "\n\n")
  }

  static func firstHeading(from html: String) -> String? {
    let pattern = #"<h[1-3][^>]*>(.*?)</h[1-3]>"#
    guard let regex = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators]),
          let match = regex.firstMatch(in: html, range: NSRange(location: 0, length: (html as NSString).length))
    else { return nil }
    let raw = (html as NSString).substring(with: match.range(at: 1))
    let cleaned = plainText(from: raw)
    return cleaned.isEmpty ? nil : cleaned
  }

  static func decodeEntities(_ text: String) -> String {
    var result = text
    let entities = [
      "&nbsp;": " ", "&amp;": "&", "&lt;": "<", "&gt;": ">",
      "&quot;": "\"", "&apos;": "'", "&#160;": " ",
    ]
    for (entity, value) in entities {
      result = result.replacingOccurrences(of: entity, with: value)
    }
    return result
  }
}

private func pathBaseName(_ href: String) -> String {
  let cleaned = (href.components(separatedBy: "#").first ?? href) as NSString
  return (cleaned.deletingPathExtension as NSString).lastPathComponent
}

private enum XMLHelper {
  static func firstAttribute(named name: String, in xml: String, tag: String) -> String? {
    let pattern = #"<\#(tag)\b[^>]*\#(name)="([^"]+)""#
    guard let regex = try? NSRegularExpression(pattern: pattern),
          let match = regex.firstMatch(in: xml, range: NSRange(location: 0, length: (xml as NSString).length))
    else { return nil }
    return (xml as NSString).substring(with: match.range(at: 1))
  }

  static func attribute(named name: String, in tagXML: String) -> String? {
    let pattern = #"\#(name)="([^"]+)""#
    guard let regex = try? NSRegularExpression(pattern: pattern),
          let match = regex.firstMatch(in: tagXML, range: NSRange(location: 0, length: (tagXML as NSString).length))
    else { return nil }
    return (tagXML as NSString).substring(with: match.range(at: 1))
  }

  static func allTags(named tag: String, in xml: String) -> [String] {
    let pattern = #"<\#(tag)\b[^>]*/?>"#
    guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
    let nsXML = xml as NSString
    return regex.matches(in: xml, range: NSRange(location: 0, length: nsXML.length))
      .map { nsXML.substring(with: $0.range) }
  }

  static func firstTagContent(named tag: String, in xml: String) -> String? {
    let pattern = #"<\#(tag)[^>]*>(.*?)</\#(tag)>"#
    guard let regex = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators]),
          let match = regex.firstMatch(in: xml, range: NSRange(location: 0, length: (xml as NSString).length))
    else { return nil }
    return (xml as NSString).substring(with: match.range(at: 1)).trimmingCharacters(in: .whitespacesAndNewlines)
  }
}

private extension URL {
  var fileSize: Int? {
    (try? resourceValues(forKeys: [.fileSizeKey]))?.fileSize
  }
}
