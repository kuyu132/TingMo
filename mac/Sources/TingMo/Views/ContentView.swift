import SwiftUI

struct ContentView: View {
  @Environment(BookStore.self) private var store

  var body: some View {
    NavigationSplitView {
      NavigationStack {
        sidebar
      }
    } detail: {
      NavigationStack {
        detail
      }
    }
    .navigationSplitViewColumnWidth(min: 280, ideal: 320)
    .alert("提示", isPresented: .init(
      get: { store.importError != nil },
      set: { if !$0 { store.importError = nil } }
    )) {
      Button("好") { store.importError = nil }
    } message: {
      Text(store.importError ?? "")
    }
  }

  @ViewBuilder
  private var sidebar: some View {
    switch store.screen {
    case .library:
      BookListView()
    case .chapters(let bookId):
      if let book = store.book(by: bookId) {
        ChapterListView(book: book)
      } else {
        Text("未找到书籍")
      }
    }
  }

  @ViewBuilder
  private var detail: some View {
    switch store.screen {
    case .library:
      WelcomeDetailView()
    case .chapters(let bookId):
      if let book = store.book(by: bookId) {
        ExportView(book: book)
      } else {
        ContentUnavailableView("书籍不存在", systemImage: "book.closed")
      }
    }
  }
}

private struct WelcomeDetailView: View {
  var body: some View {
    ContentUnavailableView {
      Label("听墨", systemImage: "waveform")
    } description: {
      Text("拖入 TXT 或 EPUB 文件，自动分章后导出本地 TTS 语音（Sherpa / MP3 / WAV）。")
    } actions: {
      Text("支持中文 TXT（按章节标题拆分）和 EPUB（按目录拆分）")
        .font(.caption)
        .foregroundStyle(.secondary)
    }
  }
}
