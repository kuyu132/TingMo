import Foundation

enum BookCategory: String, Codable, CaseIterable {
  case novel
  case literature
  case essay
  case other

  var label: String {
    switch self {
    case .novel: return "小说"
    case .literature: return "文学"
    case .essay: return "散文"
    case .other: return "其他"
    }
  }
}

struct Chapter: Identifiable, Codable, Hashable {
  var id: String
  var title: String
  var content: String

  var paragraphs: [String] {
    content
      .components(separatedBy: .newlines)
      .map { $0.trimmingCharacters(in: .whitespaces) }
      .filter { !$0.isEmpty }
  }
}

struct Book: Identifiable, Codable, Hashable {
  var id: String
  var title: String
  var author: String
  var category: BookCategory
  var description: String?
  var chapters: [Chapter]
  var sourcePath: String?

  enum CodingKeys: String, CodingKey {
    case id, title, author, category, description, chapters, sourcePath
  }

  init(
    id: String,
    title: String,
    author: String,
    category: BookCategory,
    description: String? = nil,
    chapters: [Chapter],
    sourcePath: String? = nil
  ) {
    self.id = id
    self.title = title
    self.author = author
    self.category = category
    self.description = description
    self.chapters = chapters
    self.sourcePath = sourcePath
  }

  init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decode(String.self, forKey: .id)
    title = try container.decode(String.self, forKey: .title)
    author = try container.decode(String.self, forKey: .author)
    category = try container.decode(BookCategory.self, forKey: .category)
    description = try container.decodeIfPresent(String.self, forKey: .description)
    chapters = try container.decode([Chapter].self, forKey: .chapters)
    sourcePath = try container.decodeIfPresent(String.self, forKey: .sourcePath)
  }
}

struct ReadingProgress: Codable, Equatable {
  var bookId: String
  var chapterId: String
}
