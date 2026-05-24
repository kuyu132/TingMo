import Foundation

enum Persistence {
  private static let customBooksKey = "tingmo_custom_books"
  private static let progressKey = "tingmo_progress"
  private static let legacyCustomBooksKey = "bookvoice_custom_books"
  private static let legacyProgressKey = "bookvoice_progress"

  private static func migrateLegacyKeysIfNeeded() {
    let ud = UserDefaults.standard
    if ud.data(forKey: customBooksKey) == nil,
       let legacy = ud.data(forKey: legacyCustomBooksKey) {
      ud.set(legacy, forKey: customBooksKey)
    }
    if ud.data(forKey: progressKey) == nil,
       let legacy = ud.data(forKey: legacyProgressKey) {
      ud.set(legacy, forKey: progressKey)
    }
  }

  static func loadBooks() -> [Book] {
    migrateLegacyKeysIfNeeded()
    let builtIn = BuiltInBooks.all
    guard let data = UserDefaults.standard.data(forKey: customBooksKey),
          let custom = try? JSONDecoder().decode([Book].self, from: data)
    else {
      return builtIn
    }
    let ids = BuiltInBooks.builtInIds
    let mergedCustom = custom.filter { !ids.contains($0.id) }
    return builtIn + mergedCustom
  }

  static func saveCustomBooks(_ allBooks: [Book]) {
    let custom = allBooks.filter { !BuiltInBooks.builtInIds.contains($0.id) }
    guard let data = try? JSONEncoder().encode(custom) else { return }
    UserDefaults.standard.set(data, forKey: customBooksKey)
  }

  static func loadProgress() -> ReadingProgress? {
    migrateLegacyKeysIfNeeded()
    guard let data = UserDefaults.standard.data(forKey: progressKey),
          let progress = try? JSONDecoder().decode(ReadingProgress.self, from: data)
    else { return nil }
    return progress
  }

  static func saveProgress(_ progress: ReadingProgress) {
    guard let data = try? JSONEncoder().encode(progress) else { return }
    UserDefaults.standard.set(data, forKey: progressKey)
  }
}
