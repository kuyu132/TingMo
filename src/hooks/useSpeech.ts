import { useCallback, useEffect, useRef, useState } from 'react'

export interface SpeechOptions {
  rate?: number
  pitch?: number
  volume?: number
  lang?: string
  voiceURI?: string
}

export function useSpeech() {
  const [speaking, setSpeaking] = useState(false)
  const [paused, setPaused] = useState(false)
  const [voices, setVoices] = useState<SpeechSynthesisVoice[]>([])
  const utteranceRef = useRef<SpeechSynthesisUtterance | null>(null)

  useEffect(() => {
    const load = () => setVoices(window.speechSynthesis.getVoices())
    load()
    window.speechSynthesis.onvoiceschanged = load
    return () => {
      window.speechSynthesis.onvoiceschanged = null
    }
  }, [])

  const stop = useCallback(() => {
    window.speechSynthesis.cancel()
    utteranceRef.current = null
    setSpeaking(false)
    setPaused(false)
  }, [])

  const speak = useCallback(
    (text: string, options: SpeechOptions = {}) => {
      if (!text.trim()) return
      stop()

      const utterance = new SpeechSynthesisUtterance(text)
      utterance.lang = options.lang ?? 'zh-CN'
      utterance.rate = options.rate ?? 1
      utterance.pitch = options.pitch ?? 1
      utterance.volume = options.volume ?? 1

      if (options.voiceURI) {
        const voice = voices.find((v) => v.voiceURI === options.voiceURI)
        if (voice) utterance.voice = voice
      } else {
        const zhVoice =
          voices.find((v) => v.lang.startsWith('zh') && v.localService) ??
          voices.find((v) => v.lang.startsWith('zh'))
        if (zhVoice) utterance.voice = zhVoice
      }

      utterance.onstart = () => {
        setSpeaking(true)
        setPaused(false)
      }
      utterance.onend = () => {
        setSpeaking(false)
        setPaused(false)
        utteranceRef.current = null
      }
      utterance.onerror = () => {
        setSpeaking(false)
        setPaused(false)
        utteranceRef.current = null
      }

      utteranceRef.current = utterance
      window.speechSynthesis.speak(utterance)
    },
    [stop, voices],
  )

  const pause = useCallback(() => {
    if (window.speechSynthesis.speaking && !window.speechSynthesis.paused) {
      window.speechSynthesis.pause()
      setPaused(true)
    }
  }, [])

  const resume = useCallback(() => {
    if (window.speechSynthesis.paused) {
      window.speechSynthesis.resume()
      setPaused(false)
    }
  }, [])

  useEffect(() => () => stop(), [stop])

  return {
    speaking,
    paused,
    voices,
    speak,
    stop,
    pause,
    resume,
    supported: typeof window !== 'undefined' && 'speechSynthesis' in window,
  }
}
