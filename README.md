# 听墨 TingMo

把文字，读进耳朵。

本地听书应用：**选书 → 分章阅读 → 文本转语音**。包含 Web 版与 macOS 桌面版。

## 目录

| 目录 | 说明 |
|------|------|
| [`web/`](web/) | React + Vite，浏览器 Web Speech API |
| [`mac/`](mac/) | Swift + SwiftUI，系统语音 + Sherpa 离线 TTS |

## Web 版

```bash
cd web
npm install
npm run dev
```

## macOS 版

```bash
cd mac
swift build -c release
.build/release/TingMo
```

要求 macOS 14+、Xcode 15+ 或 Swift 5.9+。

## 导入书籍

两端的 JSON 格式一致，示例见 `web/public/sample-book.json` 与 `mac/Resources/sample-book.json`。

`category`: `novel` | `literature` | `essay` | `other`
