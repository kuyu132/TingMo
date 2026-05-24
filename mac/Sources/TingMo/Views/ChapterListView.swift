import SwiftUI

struct ChapterListView: View {
  @Environment(BookStore.self) private var store
  let book: Book

  var body: some View {
    List {
      Section {
        VStack(alignment: .leading, spacing: 4) {
          Text(book.title).font(.title3.bold())
          Text(book.author).foregroundStyle(.secondary)
          if let source = book.sourcePath {
            Text(source).font(.caption2).foregroundStyle(.tertiary).lineLimit(1)
          }
        }
        .padding(.vertical, 4)
      }

      Section {
        HStack {
          Button("全选") { store.selectAllChapters(for: book) }
          Button("全不选") { store.deselectAllChapters() }
        }
      }

      Section("章节（\(store.selectedChapterIds.count)/\(book.chapters.count)）") {
        ForEach(Array(book.chapters.enumerated()), id: \.element.id) { index, chapter in
          HStack(spacing: 12) {
            Toggle("", isOn: Binding(
              get: { store.selectedChapterIds.contains(chapter.id) },
              set: { _ in store.toggleChapterSelection(chapter.id) }
            ))
            .toggleStyle(.checkbox)
            .labelsHidden()

            VStack(alignment: .leading, spacing: 2) {
              Text("\(index + 1). \(chapter.title)")
                .lineLimit(2)
              Text("\(chapter.content.count) 字")
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture {
              store.selectChapterForPreview(chapter.id)
            }
          }
          .padding(.vertical, 2)
          .listRowBackground(
            store.previewChapterId == chapter.id
              ? Color.accentColor.opacity(0.12)
              : Color.clear
          )
        }
      }
    }
    .listStyle(.sidebar)
    .navigationTitle(book.title)
    .toolbar {
      ToolbarItem(placement: .navigation) {
        Button("书库") { store.goToLibrary() }
      }
    }
  }
}
