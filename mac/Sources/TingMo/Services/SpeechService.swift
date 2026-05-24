import AVFoundation
import Observation

enum SpeechDefaults {
  static let defaultRate: Float = 0.42
}

@MainActor
@Observable
final class SpeechService: NSObject {
  private let synthesizer = AVSpeechSynthesizer()
  var isSpeaking = false
  var isPaused = false

  private(set) var chineseVoices: [AVSpeechSynthesisVoice] = []

  var selectedVoiceIdentifier: String?
  var rate: Float = SpeechDefaults.defaultRate
  var pitch: Float = 1.0

  override init() {
    super.init()
    synthesizer.delegate = self
    reloadVoices()
  }

  func reloadVoices() {
    chineseVoices = AVSpeechSynthesisVoice.speechVoices()
      .filter { $0.language.hasPrefix("zh") }
      .sorted { $0.name < $1.name }
    if selectedVoiceIdentifier == nil {
      selectedVoiceIdentifier = chineseVoices.first?.identifier
    }
  }

  func speak(_ text: String) {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return }
    stop()

    let utterance = AVSpeechUtterance(string: trimmed)
    if let id = selectedVoiceIdentifier,
       let voice = AVSpeechSynthesisVoice(identifier: id) {
      utterance.voice = voice
    } else {
      utterance.voice = AVSpeechSynthesisVoice(language: "zh-CN")
    }
    utterance.rate = rate
    utterance.pitchMultiplier = pitch

    synthesizer.speak(utterance)
    isSpeaking = true
    isPaused = false
  }

  func pause() {
    guard synthesizer.isSpeaking else { return }
    synthesizer.pauseSpeaking(at: .immediate)
    isPaused = true
  }

  func resume() {
    guard isPaused else { return }
    synthesizer.continueSpeaking()
    isPaused = false
  }

  func stop() {
    synthesizer.stopSpeaking(at: .immediate)
    isSpeaking = false
    isPaused = false
  }
}

extension SpeechService: AVSpeechSynthesizerDelegate {
  nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
    Task { @MainActor in
      self.isSpeaking = false
      self.isPaused = false
    }
  }

  nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
    Task { @MainActor in
      self.isSpeaking = false
      self.isPaused = false
    }
  }
}
