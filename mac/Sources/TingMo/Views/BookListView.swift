import SwiftUI

struct BookListView: View {
  @Environment(BookStore.self) private var store
  @State private var removalCandidate: Book?

  var body: some View {
    List {
      Section {
        ImportDropView()
          .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
          .listRowBackground(Color.clear)
      }

      Section("书库") {
        if store.books.isEmpty {
          Label("暂无书籍", systemImage: "books.vertical")
            .foregroundStyle(.secondary)
        } else {
          ForEach(store.books) { book in
            BookRow(book: book)
              .contentShape(Rectangle())
              .onTapGesture {
                store.selectBook(book)
              }
              .contextMenu {
                if store.canRemoveBook(book) {
                  Button(role: .destructive) {
                    removalCandidate = book
                  } label: {
                    Label("从书库移除", systemImage: "trash")
                  }
                }
              }
          }
        }
      }
    }
    .listStyle(.sidebar)
    .navigationTitle("听墨")
    .toolbar {
      ToolbarItem(placement: .primaryAction) {
        Button {
          store.pickImportFile()
        } label: {
          Label("导入文件", systemImage: "plus")
        }
      }
    }
    .confirmationDialog(
      "从书库移除这本书？",
      isPresented: Binding(
        get: { removalCandidate != nil },
        set: { if !$0 { removalCandidate = nil } }
      ),
      presenting: removalCandidate
    ) { book in
      Button("移除《\(book.title)》", role: .destructive) {
        store.removeBook(book)
        removalCandidate = nil
      }
      Button("取消", role: .cancel) {
        removalCandidate = nil
      }
    } message: { _ in
      Text("只会移除应用中的书籍记录，不会删除原始文件。")
    }
  }
}

private struct BookRow: View {
  let book: Book

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      HStack {
        Text(book.sourcePath == nil ? book.category.label : "导入")
          .font(.caption2.weight(.medium))
          .padding(.horizontal, 6)
          .padding(.vertical, 2)
          .background(book.sourcePath == nil ? .blue.opacity(0.16) : .green.opacity(0.16))
          .clipShape(Capsule())
        Spacer()
        Text("\(book.chapters.count) 章")
          .font(.caption2)
          .foregroundStyle(.secondary)
      }
      Text(book.title)
        .font(.headline)
        .lineLimit(2)
      Text(book.author)
        .font(.subheadline)
        .foregroundStyle(.secondary)
        .lineLimit(1)
    }
    .padding(.vertical, 6)
  }
}
