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
    .navigationSplitViewColumnWidth(min: 300, ideal: 340)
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
    VStack(alignment: .leading, spacing: 18) {
      Image(systemName: "waveform")
        .font(.system(size: 44, weight: .semibold))
        .foregroundStyle(.blue)

      VStack(alignment: .leading, spacing: 8) {
        Text("听墨")
          .font(.largeTitle.bold())
        Text("拖入 TXT 或 EPUB 文件，自动分章后导出本地 TTS 语音。")
          .font(.title3)
          .foregroundStyle(.secondary)
      }

      HStack(spacing: 12) {
        Label("章节拆分", systemImage: "list.bullet.rectangle")
        Label("试听预览", systemImage: "play.circle")
        Label("MP3 / WAV", systemImage: "waveform.badge.plus")
      }
      .font(.callout)
      .foregroundStyle(.secondary)
    }
    .padding(40)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    .background(Color(nsColor: .textBackgroundColor).opacity(0.45))
  }
}
