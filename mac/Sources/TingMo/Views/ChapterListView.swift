import SwiftUI

struct ChapterListView: View {
  @Environment(BookStore.self) private var store
  let book: Book

  var body: some View {
    List {
      Section {
        VStack(alignment: .leading, spacing: 6) {
          Text(book.title)
            .font(.title3.bold())
            .lineLimit(2)
          Text(book.author)
            .font(.subheadline)
            .foregroundStyle(.secondary)
          if let source = book.sourcePath {
            Text(source)
              .font(.caption2.monospaced())
              .foregroundStyle(.tertiary)
              .lineLimit(1)
          }
        }
        .padding(.vertical, 6)
      }

      Section {
        HStack(spacing: 8) {
          Button {
            store.selectAllChapters(for: book)
          } label: {
            Label("全选", systemImage: "checkmark.circle")
          }
          Button {
            store.deselectAllChapters()
          } label: {
            Label("清空", systemImage: "circle")
          }
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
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
                .font(.callout)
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
          .padding(.vertical, 5)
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
        Button {
          store.goToLibrary()
        } label: {
          Label("书库", systemImage: "chevron.left")
        }
      }
    }
  }
}
