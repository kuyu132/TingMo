import AVFoundation
import SwiftUI

struct ExportView: View {
  @Environment(BookStore.self) private var store
  let book: Book

  var body: some View {
    @Bindable var speech = store.speech

    ScrollView {
      ViewThatFits(in: .horizontal) {
        HStack(alignment: .top, spacing: 20) {
          mainColumn
            .frame(minWidth: 460, maxWidth: .infinity, alignment: .topLeading)
          settingsColumn
            .frame(width: 340, alignment: .topLeading)
        }
        .padding(24)

        VStack(alignment: .leading, spacing: 16) {
          mainColumn
          settingsColumn
        }
        .padding(20)
      }
      .frame(maxWidth: 1120, alignment: .topLeading)
      .frame(maxWidth: .infinity)
    }
    .background(Color(nsColor: .textBackgroundColor).opacity(0.45))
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
    .alert("AI 简介错误", isPresented: .init(
      get: { store.chapterSummaryState.error != nil },
      set: { if !$0 { store.chapterSummaryState.error = nil } }
    )) {
      Button("好") { store.chapterSummaryState.error = nil }
    } message: {
      Text(store.chapterSummaryState.error ?? "")
    }
  }

  private var mainColumn: some View {
    VStack(alignment: .leading, spacing: 16) {
      header
      contentPreviewSection
      if store.exportState.isExporting, let progress = store.exportState.progress {
        progressSection(progress)
      }
      if !store.exportState.completedURLs.isEmpty {
        completedSection
      }
    }
  }

  private var settingsColumn: some View {
    VStack(alignment: .leading, spacing: 16) {
      outputSection
      voiceSection
      aiSummarySection
      exportActions
    }
  }

  private var header: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack(alignment: .firstTextBaseline, spacing: 12) {
        VStack(alignment: .leading, spacing: 5) {
          Text(book.title)
            .font(.title2.bold())
            .lineLimit(2)
          Text(book.author)
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }
        Spacer()
        Label("\(store.selectedChapterIds.count)/\(book.chapters.count)", systemImage: "checklist")
          .font(.callout.weight(.medium))
          .foregroundStyle(.secondary)
          .padding(.horizontal, 10)
          .padding(.vertical, 5)
          .background(.secondary.opacity(0.12))
          .clipShape(RoundedRectangle(cornerRadius: 8))
      }

      if let description = book.description, !description.isEmpty {
        Text(description)
          .font(.callout)
          .foregroundStyle(.secondary)
          .lineLimit(3)
      } else {
        Text("选择章节后可试听前 \(PreviewLimits.maxCharacters) 字，导出时会生成完整章节音频。")
          .font(.callout)
          .foregroundStyle(.secondary)
      }
    }
  }

  @ViewBuilder
  private var contentPreviewSection: some View {
    if let chapter = store.previewChapter(in: book) {
      VStack(alignment: .leading, spacing: 14) {
        HStack(alignment: .center) {
          VStack(alignment: .leading, spacing: 4) {
            Label {
              Text(chapter.title)
                .font(.headline)
                .lineLimit(2)
            } icon: {
              Image(systemName: "text.book.closed")
            }

            HStack(spacing: 8) {
              Text("\(chapter.content.count) 字")
              if chapter.content.count > PreviewLimits.maxCharacters {
                Text("试听前 \(PreviewLimits.maxCharacters) 字")
              }
              if !store.selectedChapterIds.contains(chapter.id) {
                Text("未勾选导出")
                  .foregroundStyle(.orange)
              }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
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
      .panelBackground()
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
        Button {
          store.stopPlayback()
        } label: {
          Label("取消", systemImage: "xmark")
        }
          .buttonStyle(.bordered)
      } else if store.ttsEngine == .system && speech.isSpeaking && !speech.isPaused {
        Button {
          speech.pause()
        } label: {
          Label("暂停", systemImage: "pause.fill")
        }
          .buttonStyle(.bordered)
      } else if store.ttsEngine == .system && speech.isPaused {
        Button {
          speech.resume()
        } label: {
          Label("继续", systemImage: "play.fill")
        }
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
        Button {
          store.stopPlayback()
        } label: {
          Label("停止", systemImage: "stop.fill")
        }
          .buttonStyle(.bordered)
      }
    }
  }

  private var outputSection: some View {
    @Bindable var store = store

    return VStack(alignment: .leading, spacing: 12) {
      Label("输出", systemImage: "folder")
        .font(.headline)

      VStack(alignment: .leading, spacing: 8) {
        Text(store.outputDirectory?.path ?? "未选择文件夹")
          .font(.caption.monospaced())
          .lineLimit(2)
          .foregroundStyle(store.outputDirectory == nil ? .secondary : .primary)
          .frame(maxWidth: .infinity, alignment: .leading)

        Button {
          store.pickOutputDirectory()
        } label: {
          Label("选择文件夹", systemImage: "folder.badge.plus")
        }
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
    .panelBackground()
  }

  private var voiceSection: some View {
    @Bindable var speech = store.speech
    @Bindable var store = store

    return VStack(alignment: .leading, spacing: 12) {
      Label("语音", systemImage: "waveform")
        .font(.headline)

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
    .panelBackground()
  }

  private var exportActions: some View {
    VStack(alignment: .leading, spacing: 10) {
      Button {
        store.exportSelectedChapters(for: book)
      } label: {
        Label("导出选中章节", systemImage: "square.and.arrow.down")
      }
      .buttonStyle(.borderedProminent)
      .controlSize(.large)
      .frame(maxWidth: .infinity, alignment: .leading)
      .disabled(store.exportState.isExporting || store.selectedChapterIds.isEmpty)

      if store.exportState.isExporting {
        Button {
          store.cancelExport()
        } label: {
          Label("取消导出", systemImage: "xmark.circle")
        }
          .foregroundStyle(.red)
      }

      Divider()

      Button {
        store.generateChapterSummariesLRC(for: book)
      } label: {
        Label("生成章节简介 LRC", systemImage: "text.badge.star")
      }
      .buttonStyle(.bordered)
      .controlSize(.large)
      .disabled(store.chapterSummaryState.isGenerating || store.selectedChapterIds.isEmpty)

      if store.chapterSummaryState.isGenerating {
        if let progress = store.chapterSummaryState.progress {
          ProgressView(value: progress.fraction) {
            Text("正在生成：\(progress.chapterTitle)")
              .lineLimit(1)
          }
          Text("\(progress.currentIndex) / \(progress.total)")
            .font(.caption2)
            .foregroundStyle(.secondary)
        } else {
          ProgressView("准备生成章节简介")
        }

        Button {
          store.cancelChapterSummaryGeneration()
        } label: {
          Label("取消生成", systemImage: "xmark.circle")
        }
        .foregroundStyle(.red)
      }

      if let url = store.chapterSummaryState.completedURL {
        HStack(spacing: 8) {
          VStack(alignment: .leading, spacing: 2) {
            Text(url.lastPathComponent)
              .font(.caption)
              .lineLimit(1)
            Text("歌词格式文件")
              .font(.caption2)
              .foregroundStyle(.secondary)
          }
          Spacer()
          Button {
            store.revealChapterSummaryFile()
          } label: {
            Image(systemName: "magnifyingglass")
          }
          .buttonStyle(.bordered)
          .help("在 Finder 中显示")
        }
      }
    }
    .padding(16)
    .panelBackground()
  }

  private var aiSummarySection: some View {
    @Bindable var store = store

    return VStack(alignment: .leading, spacing: 12) {
      Label("AI 简介", systemImage: "sparkles")
        .font(.headline)

      SecureField("API Key", text: $store.aiSettings.apiKey)
        .textFieldStyle(.roundedBorder)

      TextField("接口地址", text: $store.aiSettings.baseURL)
        .textFieldStyle(.roundedBorder)

      TextField("模型", text: $store.aiSettings.model)
        .textFieldStyle(.roundedBorder)

      Text("使用 OpenAI 兼容的 /chat/completions 接口，输出为 .lrc 歌词文件。")
        .font(.caption2)
        .foregroundStyle(.tertiary)
    }
    .padding(16)
    .panelBackground()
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
    .panelBackground()
  }

  private var completedSection: some View {
    VStack(alignment: .leading, spacing: 12) {
      Label("导出完成", systemImage: "checkmark.circle.fill")
        .foregroundStyle(.green)
        .font(.headline)
      Text("共 \(store.exportState.completedURLs.count) 个 \(store.exportFormat.displayName) 文件")
        .font(.caption)
        .foregroundStyle(.secondary)

      Button {
        store.openCompletedExportFolder()
      } label: {
        Label("打开输出文件夹", systemImage: "folder")
      }
      .buttonStyle(.bordered)
      .disabled(store.exportState.completedDirectory == nil)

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

          Button {
            store.revealInFinder(url)
          } label: {
            Image(systemName: "magnifyingglass")
          }
          .buttonStyle(.bordered)
          .help("在 Finder 中显示")
        }
      }
    }
    .padding(16)
    .panelBackground()
  }
}

private extension View {
  func panelBackground() -> some View {
    background(.regularMaterial)
      .overlay {
        RoundedRectangle(cornerRadius: 8)
          .strokeBorder(.separator.opacity(0.35))
      }
      .clipShape(RoundedRectangle(cornerRadius: 8))
  }
}
