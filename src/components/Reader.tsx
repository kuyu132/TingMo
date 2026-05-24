import { useEffect, useMemo, useState } from 'react'
import type { Book, Chapter } from '../types/book'
import { useSpeech } from '../hooks/useSpeech'

interface Props {
  book: Book
  chapter: Chapter
  onBack: () => void
}

export function Reader({ book, chapter, onBack }: Props) {
  const { speaking, paused, voices, speak, stop, pause, resume, supported } = useSpeech()
  const [rate, setRate] = useState(1)
  const [pitch, setPitch] = useState(1)
  const [voiceURI, setVoiceURI] = useState('')

  const paragraphs = useMemo(
    () => chapter.content.split(/\n+/).map((p) => p.trim()).filter(Boolean),
    [chapter.content],
  )

  const zhVoices = useMemo(
    () => voices.filter((v) => v.lang.startsWith('zh')),
    [voices],
  )

  useEffect(() => {
    return () => stop()
  }, [chapter.id, stop])

  const readAll = () => {
    speak(chapter.content, { rate, pitch, voiceURI: voiceURI || undefined, lang: 'zh-CN' })
  }

  const readParagraph = (text: string) => {
    speak(text, { rate, pitch, voiceURI: voiceURI || undefined, lang: 'zh-CN' })
  }

  if (!supported) {
    return (
      <section className="panel">
        <p>当前浏览器不支持语音合成，请使用 Chrome / Safari / Edge。</p>
        <button type="button" className="btn" onClick={onBack}>
          返回
        </button>
      </section>
    )
  }

  return (
    <section className="panel reader">
      <div className="panel-toolbar">
        <button type="button" className="btn ghost" onClick={onBack}>
          ← 章节列表
        </button>
        <span className="breadcrumb">
          {book.title} / {chapter.title}
        </span>
      </div>

      <div className="tts-controls">
        <button type="button" className="btn primary" onClick={readAll} disabled={speaking && !paused}>
          朗读本章
        </button>
        {speaking && !paused && (
          <button type="button" className="btn" onClick={pause}>
            暂停
          </button>
        )}
        {paused && (
          <button type="button" className="btn" onClick={resume}>
            继续
          </button>
        )}
        {(speaking || paused) && (
          <button type="button" className="btn danger" onClick={stop}>
            停止
          </button>
        )}

        <label className="control">
          语速
          <input
            type="range"
            min={0.5}
            max={2}
            step={0.1}
            value={rate}
            onChange={(e) => setRate(Number(e.target.value))}
          />
          <span>{rate.toFixed(1)}x</span>
        </label>
        <label className="control">
          音调
          <input
            type="range"
            min={0.5}
            max={1.5}
            step={0.1}
            value={pitch}
            onChange={(e) => setPitch(Number(e.target.value))}
          />
        </label>
        {zhVoices.length > 0 && (
          <label className="control">
            语音
            <select value={voiceURI} onChange={(e) => setVoiceURI(e.target.value)}>
              <option value="">系统默认中文</option>
              {zhVoices.map((v) => (
                <option key={v.voiceURI} value={v.voiceURI}>
                  {v.name} ({v.lang})
                </option>
              ))}
            </select>
          </label>
        )}
      </div>

      <article className="chapter-content">
        {paragraphs.map((para, i) => (
          <p key={i}>
            {para}
            <button
              type="button"
              className="para-speak"
              title="朗读本段"
              onClick={() => readParagraph(para)}
            >
              🔊
            </button>
          </p>
        ))}
      </article>
    </section>
  )
}
