import AVFoundation
import SwiftUI

struct ExportView: View {
  @Environment(BookStore.self) private var store
  let book: Book

  var body: some View {
    @Bindable var speech = store.speech

    ScrollView {
      VStack(alignment: .leading, spacing: 20) {
        header
        contentPreviewSection
        outputSection
        voiceSection
        exportActions
        if store.exportState.isExporting, let progress = store.exportState.progress {
          progressSection(progress)
        }
        if !store.exportState.completedURLs.isEmpty {
          completedSection
        }
      }
      .padding(24)
      .frame(maxWidth: 720, alignment: .leading)
      .frame(maxWidth: .infinity)
    }
    .navigationTitle("导出语音")
    .onAppear {
      if store.previewChapter(in: book) == nil {
        store.previewChapterId = book.chapters.first { store.selectedChapterIds.contains($0.id) }?.id
      }
      store.refreshSherpaModels()
    }
    .toolbar {
      ToolbarItem(placement: .navigation) {
        Button("书库") { store.goToLibrary() }
      }
    }
    .alert("导出错误", isPresented: .init(
      get: { store.exportState.error != nil },
      set: { if !$0 { store.exportState.error = nil } }
    )) {
      Button("好") { store.exportState.error = nil }
    } message: {
      Text(store.exportState.error ?? "")
    }
  }

  private var header: some View {
    VStack(alignment: .leading, spacing: 6) {
      Text(book.title).font(.title2.bold())
      Text(book.author).foregroundStyle(.secondary)
      Text("共 \(book.chapters.count) 章，已选 \(store.selectedChapterIds.count) 章")
        .font(.caption)
        .foregroundStyle(.tertiary)
    }
  }

  @ViewBuilder
  private var contentPreviewSection: some View {
    if let chapter = store.previewChapter(in: book) {
      VStack(alignment: .leading, spacing: 12) {
        HStack(alignment: .center) {
          VStack(alignment: .leading, spacing: 4) {
            Text(chapter.title).font(.headline)
            Text("\(chapter.content.count) 字")
              .font(.caption)
              .foregroundStyle(.secondary)
            if chapter.content.count > PreviewLimits.maxCharacters {
              Text("试听前 \(PreviewLimits.maxCharacters) 字，导出全文")
                .font(.caption2)
                .foregroundStyle(.tertiary)
            }
            if !store.selectedChapterIds.contains(chapter.id) {
              Text("未勾选导出")
                .font(.caption2)
                .foregroundStyle(.orange)
            }
          }
          Spacer()
          previewControls(for: chapter)
        }

        ScrollView {
          Text(chapter.content)
            .font(.body)
            .lineSpacing(6)
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minHeight: 180, maxHeight: 360)
      }
      .padding(16)
      .background(.quaternary.opacity(0.4))
      .clipShape(RoundedRectangle(cornerRadius: 12))
    } else {
      ContentUnavailableView("选择章节", systemImage: "text.book.closed", description: Text("在左侧点击章节查看正文并试听"))
        .frame(minHeight: 160)
    }
  }

  private func previewControls(for chapter: Chapter) -> some View {
    @Bindable var speech = store.speech

    return HStack(spacing: 8) {
      if store.isPreviewGenerating {
        ProgressView()
          .controlSize(.small)
        Button("取消") { store.stopPlayback() }
          .buttonStyle(.bordered)
      } else if store.ttsEngine == .system && speech.isSpeaking && !speech.isPaused {
        Button("暂停") { speech.pause() }
          .buttonStyle(.bordered)
      } else if store.ttsEngine == .system && speech.isPaused {
        Button("继续") { speech.resume() }
          .buttonStyle(.bordered)
      } else {
        Button {
          store.previewSpeak(chapter)
        } label: {
          Label(
            store.audioPlayer.isPlaying ? "播放中" : "试听",
            systemImage: store.audioPlayer.isPlaying ? "speaker.wave.2.fill" : "play.fill"
          )
        }
        .buttonStyle(.borderedProminent)
      }

      if (store.ttsEngine == .system && (speech.isSpeaking || speech.isPaused)) || store.audioPlayer.isPlaying {
        Button("停止") { store.stopPlayback() }
          .buttonStyle(.bordered)
      }
    }
  }

  private var outputSection: some View {
    @Bindable var store = store

    return VStack(alignment: .leading, spacing: 8) {
      Text("输出位置").font(.headline)
      HStack {
        Text(store.outputDirectory?.path ?? "未选择文件夹")
          .font(.caption)
          .lineLimit(2)
          .foregroundStyle(store.outputDirectory == nil ? .secondary : .primary)
        Spacer()
        Button("选择文件夹…") { store.pickOutputDirectory() }
          .buttonStyle(.bordered)
      }

      Picker("导出格式", selection: $store.exportFormat) {
        ForEach(AudioExportFormat.allCases) { format in
          Text(format.displayName).tag(format)
        }
      }
      .pickerStyle(.segmented)

      Text("每章导出为独立 \(store.exportFormat.displayName) 文件，保存在「文件夹/书名/」下")
        .font(.caption2)
        .foregroundStyle(.tertiary)
    }
    .padding(16)
    .background(.quaternary.opacity(0.4))
    .clipShape(RoundedRectangle(cornerRadius: 12))
  }

  private var voiceSection: some View {
    @Bindable var speech = store.speech
    @Bindable var store = store

    return VStack(alignment: .leading, spacing: 12) {
      Text("语音设置").font(.headline)

      Picker("语音引擎", selection: $store.ttsEngine) {
        ForEach(TTSEngine.allCases) { engine in
          Text(engine.displayName).tag(engine)
        }
      }
      .pickerStyle(.segmented)

      if store.ttsEngine == .sherpa {
        Picker("本地模型", selection: Binding(
          get: { store.sherpaModel },
          set: { store.selectSherpaModel($0) }
        )) {
          ForEach(SherpaModelID.allCases) { model in
            let available = store.sherpaModels.first(where: { $0.id == model })?.available ?? false
            Text(available ? model.displayName : "\(model.displayName)（未下载）").tag(model)
          }
        }

        if let info = store.sherpaModels.first(where: { $0.id == store.sherpaModel }), !info.speakers.isEmpty {
          Picker("发音人", selection: $store.sherpaSpeakerId) {
            ForEach(info.speakers) { speaker in
              Text(speaker.name).tag(speaker.id)
            }
          }
        }

        if let info = store.sherpaModels.first(where: { $0.id == store.sherpaModel }), !info.available {
          Text("模型文件位于 ~/Documents/Models/sherpa-tts，请等待下载完成或重新下载。")
            .font(.caption2)
            .foregroundStyle(.orange)
        }

        LabeledContent("语速") {
          Slider(value: $speech.rate, in: AVSpeechUtteranceMinimumSpeechRate ... AVSpeechUtteranceMaximumSpeechRate)
        }
      } else {
        LabeledContent("语速") {
          Slider(value: $speech.rate, in: AVSpeechUtteranceMinimumSpeechRate ... AVSpeechUtteranceMaximumSpeechRate)
        }

        LabeledContent("音调") {
          Slider(value: $speech.pitch, in: 0.5 ... 2.0)
        }

        if !speech.chineseVoices.isEmpty {
          Picker("语音", selection: Binding(
            get: { speech.selectedVoiceIdentifier ?? "" },
            set: { speech.selectedVoiceIdentifier = $0.isEmpty ? nil : $0 }
          )) {
            ForEach(speech.chineseVoices, id: \.identifier) { voice in
              Text("\(voice.name) (\(voice.language))").tag(voice.identifier)
            }
          }
        }
      }
    }
    .padding(16)
    .background(.quaternary.opacity(0.4))
    .clipShape(RoundedRectangle(cornerRadius: 12))
  }

  private var exportActions: some View {
    HStack(spacing: 12) {
      Button("导出选中章节") {
        store.exportSelectedChapters(for: book)
      }
      .buttonStyle(.borderedProminent)
      .disabled(store.exportState.isExporting || store.selectedChapterIds.isEmpty)

      if store.exportState.isExporting {
        Button("取消") { store.cancelExport() }
          .foregroundStyle(.red)
      }
    }
  }

  private func progressSection(_ progress: ExportProgress) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      Text("正在导出：\(progress.chapterTitle)")
        .font(.subheadline)
      ProgressView(value: progress.fraction)
      Text("\(progress.currentIndex) / \(progress.total)")
        .font(.caption)
        .foregroundStyle(.secondary)
    }
    .padding(16)
    .background(.quaternary.opacity(0.4))
    .clipShape(RoundedRectangle(cornerRadius: 12))
  }

  private var completedSection: some View {
    VStack(alignment: .leading, spacing: 12) {
      Label("导出完成", systemImage: "checkmark.circle.fill")
        .foregroundStyle(.green)
        .font(.headline)
      Text("共 \(store.exportState.completedURLs.count) 个 \(store.exportFormat.displayName) 文件")
        .font(.caption)
        .foregroundStyle(.secondary)

      ForEach(store.exportState.completedURLs, id: \.self) { url in
        HStack(spacing: 12) {
          VStack(alignment: .leading, spacing: 2) {
            Text(url.deletingPathExtension().lastPathComponent)
              .font(.subheadline)
              .lineLimit(1)
            Text(url.path)
              .font(.caption2)
              .foregroundStyle(.tertiary)
              .lineLimit(1)
          }
          Spacer()
          Button {
            store.playExportedFile(url)
          } label: {
            Image(systemName: store.audioPlayer.playingURL == url && store.audioPlayer.isPlaying ? "stop.fill" : "play.fill")
          }
          .buttonStyle(.bordered)
          .help(store.audioPlayer.playingURL == url && store.audioPlayer.isPlaying ? "停止" : "试听")
        }
      }
    }
    .padding(16)
    .background(.quaternary.opacity(0.4))
    .clipShape(RoundedRectangle(cornerRadius: 12))
  }
}
