import SwiftUI
import UniformTypeIdentifiers

struct ImportDropView: View {
  @Environment(BookStore.self) private var store
  @State private var isTargeted = false

  var body: some View {
    VStack(spacing: 12) {
      Image(systemName: "arrow.down.doc")
        .font(.system(size: 36))
        .foregroundStyle(isTargeted ? .blue : .secondary)
      Text("拖入 TXT 或 EPUB 文件")
        .font(.headline)
      Text("自动识别章节，使用本地 Sherpa 模型导出 MP3 或 WAV")
        .font(.caption)
        .foregroundStyle(.secondary)
      Button("选择文件…") {
        store.pickImportFile()
      }
      .buttonStyle(.bordered)
    }
    .frame(maxWidth: .infinity)
    .padding(.vertical, 24)
    .background(isTargeted ? Color.blue.opacity(0.08) : Color.clear)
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
