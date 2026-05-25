import Foundation

enum Persistence {
  private static let customBooksKey = "tingmo_custom_books"
  private static let progressKey = "tingmo_progress"
  private static let outputDirectoryKey = "tingmo_output_directory"
  private static let aiSettingsKey = "tingmo_ai_settings"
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

  static func loadOutputDirectory() -> URL? {
    guard let path = UserDefaults.standard.string(forKey: outputDirectoryKey),
          !path.isEmpty
    else { return nil }
    return URL(fileURLWithPath: path, isDirectory: true)
  }

  static func saveOutputDirectory(_ url: URL?) {
    if let url {
      UserDefaults.standard.set(url.path, forKey: outputDirectoryKey)
    } else {
      UserDefaults.standard.removeObject(forKey: outputDirectoryKey)
    }
  }

  static func loadAISettings() -> AISettings {
    guard let data = UserDefaults.standard.data(forKey: aiSettingsKey),
          let settings = try? JSONDecoder().decode(AISettings.self, from: data)
    else { return AISettings() }
    return settings
  }

  static func saveAISettings(_ settings: AISettings) {
    guard let data = try? JSONEncoder().encode(settings) else { return }
    UserDefaults.standard.set(data, forKey: aiSettingsKey)
  }
}
