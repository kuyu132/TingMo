# 听墨 TingMo

本地运行的 **选书 → 分章阅读 → 文本转语音** 应用。

## 功能

- **书库**：浏览内置示例（红楼梦、西游记节选、唐诗等）
- **分章**：小说按「第一回、第二回」；文学类按篇目分章
- **朗读**：整章朗读、单段朗读；可调语速、音调、中文语音
- **导入**：支持 JSON 格式导入自己的书籍
- **进度**：自动记住上次阅读的书籍与章节

## 快速开始

```bash
cd TingMo
npm install
npm run dev
```

浏览器打开终端显示的地址（通常是 http://localhost:5173）。

> 语音合成依赖浏览器 **Web Speech API**，推荐使用 Chrome 或 Safari，并确保系统已安装中文语音包。

## 导入书籍 JSON 格式

```json
{
  "id": "unique-id",
  "title": "书名",
  "author": "作者",
  "category": "novel",
  "description": "可选简介",
  "chapters": [
    {
      "id": "ch1",
      "title": "第一章 标题",
      "content": "本章正文，支持多段落，用换行分隔。"
    }
  ]
}
```

`category` 可选：`novel` | `literature` | `essay` | `other`

也可传入 JSON 数组一次导入多本书。

## 技术栈

- React 19 + TypeScript + Vite
- 浏览器 `speechSynthesis` 实现 TTS（无需后端）

## 构建

```bash
npm run build
npm run preview
```

## 桌面版

macOS 原生应用见 [`../TingMoMac`](../TingMoMac)。
