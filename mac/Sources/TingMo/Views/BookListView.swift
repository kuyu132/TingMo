import SwiftUI

struct BookListView: View {
  @Environment(BookStore.self) private var store

  var body: some View {
    List {
      Section {
        ImportDropView()
          .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
          .listRowBackground(Color.clear)
      }

      Section("书库") {
        if store.books.isEmpty {
          Text("暂无书籍，请拖入或导入文件")
            .foregroundStyle(.secondary)
        } else {
          ForEach(store.books) { book in
            BookRow(book: book)
              .contentShape(Rectangle())
              .onTapGesture {
                store.selectBook(book)
              }
          }
        }
      }
    }
    .listStyle(.sidebar)
    .navigationTitle("听墨")
    .toolbar {
      ToolbarItem(placement: .primaryAction) {
        Button("导入文件") {
          store.pickImportFile()
        }
      }
    }
  }
}

private struct BookRow: View {
  let book: Book

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      HStack {
        if book.sourcePath != nil {
          Text("导入")
            .font(.caption2)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(.green.opacity(0.2))
            .clipShape(Capsule())
        } else {
          Text(book.category.label)
            .font(.caption2)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(.blue.opacity(0.2))
            .clipShape(Capsule())
        }
        Spacer()
        Text("\(book.chapters.count) 章")
          .font(.caption2)
          .foregroundStyle(.secondary)
      }
      Text(book.title).font(.headline)
      Text(book.author).font(.subheadline).foregroundStyle(.secondary)
    }
    .padding(.vertical, 4)
  }
}
