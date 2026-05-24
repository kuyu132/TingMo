import Foundation

enum BookImportError: LocalizedError {
  case unsupportedFormat
  case emptyContent
  case invalidEpub
  case accessDenied

  var errorDescription: String? {
    switch self {
    case .unsupportedFormat: return "仅支持 TXT 和 EPUB 格式"
    case .emptyContent: return "文件中没有可识别的章节内容"
    case .invalidEpub: return "无法解析 EPUB 结构"
    case .accessDenied: return "无法读取文件，请检查权限"
    }
  }
}

enum BookImporter {
  static func importFile(from url: URL) throws -> Book {
    let ext = url.pathExtension.lowercased()
    switch ext {
    case "txt":
      return try TxtParser.parse(url: url)
    case "epub":
      return try EpubParser.parse(url: url)
    default:
      throw BookImportError.unsupportedFormat
    }
  }
}
