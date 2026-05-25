import AppKit
import Foundation
import Observation
import UniformTypeIdentifiers

enum AppScreen: Hashable {
  case library
  case chapters(Book.ID)
}

struct ExportState {
  var isExporting = false
  var progress: ExportProgress?
  var completedURLs: [URL] = []
  var error: String?

  var completedDirectory: URL? {
    completedURLs.first?.deletingLastPathComponent()
  }
}

struct ChapterSummaryState {
  var isGenerating = false
  var progress: ChapterSummaryProgress?
  var completedURL: URL?
  var error: String?
}

enum PreviewLimits {
  static let maxCharacters = 256
}

@MainActor
@Observable
final class BookStore {
  var books: [Book] = []
  var screen: AppScreen = .library
  var importError: String?
  var selectedChapterIds: Set<String> = []
  var outputDirectory: URL? {
    didSet {
      Persistence.saveOutputDirectory(outputDirectory)
    }
  }
  var exportFormat: AudioExportFormat = .mp3
  var exportState = ExportState()
  var previewChapterId: String?
  var ttsEngine: TTSEngine = .sherpa
  var sherpaModel: SherpaModelID = .piperHuayan
  var sherpaSpeakerId: Int = SherpaModelID.piperHuayan.defaultSpeakerId
  var sherpaModels: [SherpaModelInfo] = []
  var isPreviewGenerating = false
  var aiSettings: AISettings {
    didSet {
      Persistence.saveAISettings(aiSettings)
    }
  }
  var chapterSummaryState = ChapterSummaryState()

  let speech = SpeechService()
  let audioPlayer = AudioPlayerService()
  private var exportTask: Task<Void, Never>?
  private var previewTask: Task<Void, Never>?
  private var chapterSummaryTask: Task<Void, Never>?

  init() {
    books = Persistence.loadBooks()
    outputDirectory = Persistence.loadOutputDirectory()
    aiSettings = Persistence.loadAISettings()
    refreshSherpaModels()
  }

  func refreshSherpaModels() {
    Task {
      do {
        let models = try await SherpaTTSService.loadModels()
        sherpaModels = models
        if let current = models.first(where: { $0.id == sherpaModel }), !current.available {
          if let firstAvailable = models.first(where: { $0.available }) {
            sherpaModel = firstAvailable.id
            sherpaSpeakerId = firstAvailable.speakers.first?.id ?? firstAvailable.id.defaultSpeakerId
          }
        }
      } catch {
        sherpaModels = SherpaModelID.allCases.map { model in
          SherpaModelInfo(id: model, name: model.displayName, available: false, speakers: [])
        }
      }
    }
  }

  func selectBook(_ book: Book) {
    selectedChapterIds = Set(book.chapters.map(\.id))
    previewChapterId = book.chapters.first?.id
    screen = .chapters(book.id)
  }

  func book(by id: Book.ID) -> Book? {
    books.first { $0.id == id }
  }

  func canRemoveBook(_ book: Book) -> Bool {
    !BuiltInBooks.builtInIds.contains(book.id)
  }

  func removeBook(_ book: Book) {
    guard canRemoveBook(book) else { return }
    books.removeAll { $0.id == book.id }
    Persistence.saveCustomBooks(books)
    if case .chapters(book.id) = screen {
      goToLibrary()
    }
  }

  func chapter(bookId: Book.ID, chapterId: Chapter.ID) -> Chapter? {
    book(by: bookId)?.chapters.first { $0.id == chapterId }
  }

  func goToLibrary() {
    cancelExport()
    cancelChapterSummaryGeneration()
    previewTask?.cancel()
    previewTask = nil
    isPreviewGenerating = false
    speech.stop()
    audioPlayer.stop()
    screen = .library
  }

  func selectChapterForPreview(_ chapterId: String) {
    if previewChapterId != chapterId {
      speech.stop()
    }
    previewChapterId = chapterId
  }

  func previewChapter(in book: Book) -> Chapter? {
    if let previewChapterId,
       let chapter = book.chapters.first(where: { $0.id == previewChapterId }) {
      return chapter
    }
    return book.chapters.first { selectedChapterIds.contains($0.id) }
  }

  func previewSpeak(_ chapter: Chapter) {
    audioPlayer.stop()
    speech.stop()
    previewTask?.cancel()
    previewChapterId = chapter.id
    let text = Self.previewText(for: chapter.content)

    if ttsEngine == .sherpa {
      isPreviewGenerating = true
      previewTask = Task {
        do {
          let tempWAV = FileManager.default.temporaryDirectory
            .appendingPathComponent("tingmo-preview-\(UUID().uuidString).wav")
          try await SherpaTTSService.synthesize(
            text: text,
            to: tempWAV,
            model: sherpaModel,
            speakerId: sherpaSpeakerId,
            speed: SherpaTTSPaths.sherpaSpeed(from: speech.rate)
          )
          guard !Task.isCancelled else { return }
          isPreviewGenerating = false
          audioPlayer.play(url: tempWAV)
        } catch is CancellationError {
          isPreviewGenerating = false
        } catch {
          isPreviewGenerating = false
          importError = error.localizedDescription
        }
      }
    } else {
      speech.speak(text)
    }
  }

  private static func previewText(for content: String) -> String {
    guard content.count > PreviewLimits.maxCharacters else { return content }
    return String(content.prefix(PreviewLimits.maxCharacters))
  }

  func playExportedFile(_ url: URL) {
    speech.stop()
    audioPlayer.play(url: url)
  }

  func revealInFinder(_ url: URL) {
    NSWorkspace.shared.activateFileViewerSelecting([url])
  }

  func openCompletedExportFolder() {
    guard let directory = exportState.completedDirectory else { return }
    NSWorkspace.shared.open(directory)
  }

  func revealChapterSummaryFile() {
    guard let url = chapterSummaryState.completedURL else { return }
    revealInFinder(url)
  }

  func toggleChapterSelection(_ chapterId: String) {
    if selectedChapterIds.contains(chapterId) {
      selectedChapterIds.remove(chapterId)
    } else {
      selectedChapterIds.insert(chapterId)
    }
  }

  func selectAllChapters(for book: Book) {
    selectedChapterIds = Set(book.chapters.map(\.id))
  }

  func deselectAllChapters() {
    selectedChapterIds.removeAll()
  }

  func importFile(from url: URL) {
    importError = nil
    do {
      let book = try BookImporter.importFile(from: url)
      mergeImported([book])
      selectBook(book)
    } catch {
      importError = error.localizedDescription
    }
  }

  func importJSON(from url: URL) {
    importError = nil
    do {
      let data = try Data(contentsOf: url)
      let decoder = JSONDecoder()
      if let one = try? decoder.decode(Book.self, from: data) {
        mergeImported([one])
        return
      }
      let many = try decoder.decode([Book].self, from: data)
      mergeImported(many)
    } catch {
      importError = "导入失败：\(error.localizedDescription)"
    }
  }

  private func mergeImported(_ imported: [Book]) {
    for book in imported {
      guard !book.id.isEmpty, !book.title.isEmpty, !book.chapters.isEmpty else {
        importError = "书籍缺少标题或章节"
        return
      }
      if let index = books.firstIndex(where: { $0.id == book.id }) {
        books[index] = book
      } else {
        books.append(book)
      }
    }
    Persistence.saveCustomBooks(books)
  }

  func pickImportFile() {
    let panel = NSOpenPanel()
    panel.allowedContentTypes = [.json, .plainText, .epub]
    panel.allowsMultipleSelection = false
    panel.message = "选择 TXT、EPUB 或 JSON 书籍文件"
    if panel.runModal() == .OK, let url = panel.url {
      let ext = url.pathExtension.lowercased()
      if ext == "json" {
        importJSON(from: url)
      } else {
        importFile(from: url)
      }
    }
  }

  func pickOutputDirectory() {
    let panel = NSOpenPanel()
    panel.canChooseFiles = false
    panel.canChooseDirectories = true
    panel.canCreateDirectories = true
    panel.message = "选择语音文件输出文件夹"
    if panel.runModal() == .OK, let url = panel.url {
      outputDirectory = url
    }
  }

  func exportSelectedChapters(for book: Book) {
    guard !exportState.isExporting else { return }
    guard let outputDirectory else {
      importError = "请先选择输出文件夹"
      return
    }

    let selected = book.chapters.enumerated().filter { selectedChapterIds.contains($0.element.id) }
    guard !selected.isEmpty else {
      importError = "请至少选择一个章节"
      return
    }

    let bookDir = outputDirectory.appendingPathComponent(sanitized(book.title), isDirectory: true)
    let options = ExportOptions(
      engine: ttsEngine,
      sherpaModel: sherpaModel,
      sherpaSpeakerId: sherpaSpeakerId,
      voiceIdentifier: speech.selectedVoiceIdentifier,
      rate: speech.rate,
      pitch: speech.pitch,
      format: exportFormat
    )

    exportState = ExportState(isExporting: true)
    stopPlayback()
    exportTask = Task {
      do {
        let urls = try await AudioExporter.exportChapters(
          selected.map { (index: $0.offset, chapter: $0.element) },
          to: bookDir,
          options: options
        ) { progress in
          Task { @MainActor in
            self.exportState.progress = progress
          }
        }
        exportState.completedURLs = urls
        exportState.isExporting = false
        NSWorkspace.shared.open(bookDir)
      } catch is CancellationError {
        exportState.isExporting = false
      } catch {
        exportState.isExporting = false
        exportState.error = error.localizedDescription
      }
    }
  }

  func generateChapterSummariesLRC(for book: Book) {
    guard !chapterSummaryState.isGenerating else { return }
    guard let outputDirectory else {
      importError = "请先选择输出文件夹"
      return
    }
    guard !book.chapters.isEmpty else {
      importError = "没有可生成简介的章节"
      return
    }

    let bookDir = outputDirectory.appendingPathComponent(sanitized(book.title), isDirectory: true)
    let selected = selectedChapterIds.isEmpty
      ? Array(book.chapters.enumerated())
      : book.chapters.enumerated().filter { selectedChapterIds.contains($0.element.id) }
    guard !selected.isEmpty else {
      importError = "请至少选择一个章节"
      return
    }

    chapterSummaryState = ChapterSummaryState(isGenerating: true)
    chapterSummaryTask = Task {
      do {
        let url = try await ChapterSummaryService.generateLRC(
          book: book,
          chapters: selected.map { (index: $0.offset, chapter: $0.element) },
          to: bookDir,
          settings: aiSettings
        ) { progress in
          Task { @MainActor in
            self.chapterSummaryState.progress = progress
          }
        }
        chapterSummaryState.completedURL = url
        chapterSummaryState.isGenerating = false
        revealInFinder(url)
      } catch is CancellationError {
        chapterSummaryState.isGenerating = false
      } catch {
        chapterSummaryState.isGenerating = false
        chapterSummaryState.error = error.localizedDescription
      }
    }
  }

  func cancelChapterSummaryGeneration() {
    chapterSummaryTask?.cancel()
    chapterSummaryTask = nil
    chapterSummaryState.isGenerating = false
  }

  func cancelExport() {
    exportTask?.cancel()
    exportTask = nil
    exportState = ExportState()
  }

  func stopPlayback() {
    previewTask?.cancel()
    previewTask = nil
    isPreviewGenerating = false
    speech.stop()
    audioPlayer.stop()
  }

  func selectSherpaModel(_ model: SherpaModelID) {
    sherpaModel = model
    if let info = sherpaModels.first(where: { $0.id == model }),
       let speaker = info.speakers.first(where: { $0.id == sherpaSpeakerId }) ?? info.speakers.first {
      sherpaSpeakerId = speaker.id
    } else {
      sherpaSpeakerId = model.defaultSpeakerId
    }
  }

  private func sanitized(_ title: String) -> String {
    let invalid = CharacterSet(charactersIn: "/\\:?*\"<>|")
    let cleaned = title.components(separatedBy: invalid).joined(separator: "-")
    return cleaned.isEmpty ? "book" : cleaned
  }
}

private extension UTType {
  static var epub: UTType {
    UTType(filenameExtension: "epub") ?? .data
  }
}
