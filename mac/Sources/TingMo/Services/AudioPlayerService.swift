import AVFoundation
import Observation

@MainActor
@Observable
final class AudioPlayerService: NSObject {
  private var player: AVAudioPlayer?
  var isPlaying = false
  var playingURL: URL?

  func play(url: URL) {
    if playingURL == url, isPlaying {
      stop()
      return
    }
    stop()
    do {
      let player = try AVAudioPlayer(contentsOf: url)
      player.delegate = self
      self.player = player
      player.play()
      isPlaying = true
      playingURL = url
    } catch {
      isPlaying = false
      playingURL = nil
    }
  }

  func stop() {
    player?.stop()
    player = nil
    isPlaying = false
    playingURL = nil
  }
}

extension AudioPlayerService: AVAudioPlayerDelegate {
  nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
    Task { @MainActor in
      self.isPlaying = false
      self.playingURL = nil
      self.player = nil
    }
  }
}
