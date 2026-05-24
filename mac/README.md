# 听墨 macOS 版

SwiftUI 桌面听书：书库、分章、系统 TTS、Sherpa 离线模型、EPUB/TXT/JSON 导入与音频导出。

## 运行

```bash
cd mac
swift build -c release
.build/release/TingMo
```

Xcode：打开 `Package.swift`，Scheme **TingMo**，Run (⌘R)。

## Sherpa 模型

```bash
./Scripts/download_sherpa_models.sh
```

Web 版见 [`../web/`](../web/)。
