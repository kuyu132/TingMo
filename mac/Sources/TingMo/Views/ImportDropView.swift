import SwiftUI
import UniformTypeIdentifiers

struct ImportDropView: View {
  @Environment(BookStore.self) private var store
  @State private var isTargeted = false

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack(spacing: 12) {
        Image(systemName: "arrow.down.doc")
          .font(.system(size: 24, weight: .semibold))
          .foregroundStyle(isTargeted ? .blue : .secondary)
          .frame(width: 34, height: 34)
          .background(.secondary.opacity(0.1))
          .clipShape(RoundedRectangle(cornerRadius: 8))

        VStack(alignment: .leading, spacing: 3) {
          Text("导入书籍")
            .font(.headline)
          Text("支持 TXT、EPUB、JSON")
            .font(.caption)
            .foregroundStyle(.secondary)
        }
      }

      Button {
        store.pickImportFile()
      } label: {
        Label("选择文件", systemImage: "plus")
      }
      .buttonStyle(.bordered)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(14)
    .background(isTargeted ? Color.blue.opacity(0.08) : Color.secondary.opacity(0.06))
    .overlay {
      RoundedRectangle(cornerRadius: 12)
        .strokeBorder(isTargeted ? Color.blue : Color.secondary.opacity(0.3), style: StrokeStyle(lineWidth: 2, dash: [8]))
    }
    .onDrop(of: [.fileURL], isTargeted: $isTargeted) { providers in
      handleDrop(providers)
    }
  }

  private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
    guard let provider = providers.first else { return false }
    provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier) { item, _ in
      guard let data = item as? Data,
            let url = URL(dataRepresentation: data, relativeTo: nil)
      else { return }
      let ext = url.pathExtension.lowercased()
      guard ext == "txt" || ext == "epub" else {
        Task { @MainActor in
          store.importError = "仅支持 TXT 和 EPUB 格式"
        }
        return
      }
      Task { @MainActor in
        store.importFile(from: url)
      }
    }
    return true
  }
}
