import Foundation
import AVFoundation
import MediaPlayer
import UIKit

@MainActor
final class NowPlayingManager {
    private let player: AVPlayer
    private var statusObserver: NSKeyValueObservation?
    private var artworkTask: Task<Void, Never>?
    private var currentKey = ""
    private var isLive = true

    // O app define o que fazer quando o usuário aperta "próximo" ou "anterior"
    var onNext: (() -> Void)?
    var onPrevious: (() -> Void)?

    init(player: AVPlayer) {
        self.player = player
        setupCommands()

        // Quando o player pausa ou volta a tocar, atualiza a tela de bloqueio
        statusObserver = player.observe(\.timeControlStatus) { [weak self] _, _ in
            Task { @MainActor [weak self] in self?.refreshRate() }
        }
    }

    // Chame toda vez que trocar de canal ou de vídeo
    func update(title: String, subtitle: String?, logo: URL?,
                isLive: Bool = true, duration: Double? = nil) {
        currentKey = title
        self.isLive = isLive
        setSeekCommands(enabled: !isLive)

        var info: [String: Any] = [
            MPMediaItemPropertyTitle: title,
            MPNowPlayingInfoPropertyIsLiveStream: isLive,
            MPNowPlayingInfoPropertyPlaybackRate: player.timeControlStatus == .paused ? 0.0 : 1.0
        ]
        if !isLive {
            info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = 0.0
            if let duration, duration > 0 {
                info[MPMediaItemPropertyPlaybackDuration] = duration
            }
        }
        if let subtitle { info[MPMediaItemPropertyArtist] = subtitle }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info

        // O logo é baixado depois e entra como imagem de capa
        artworkTask?.cancel()
        artworkTask = nil
        guard let logo else { return }
        let key = title
        artworkTask = Task {
            guard let (data, _) = try? await URLSession.shared.data(from: logo),
                  let image = UIImage(data: data),
                  !Task.isCancelled, key == currentKey else { return }
            var current = MPNowPlayingInfoCenter.default().nowPlayingInfo ?? [:]
            current[MPMediaItemPropertyArtwork] = Self.makeArtwork(image)
            MPNowPlayingInfoCenter.default().nowPlayingInfo = current
        }
    }

    private func refreshRate() {
        guard var info = MPNowPlayingInfoCenter.default().nowPlayingInfo else { return }
        info[MPNowPlayingInfoPropertyPlaybackRate] = player.timeControlStatus == .paused ? 0.0 : 1.0
        if !isLive {
            let seconds = player.currentTime().seconds
            if seconds.isFinite {
                info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = seconds
            }
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    private func seek(to seconds: Double) {
        let target = CMTime(seconds: max(seconds, 0), preferredTimescale: 600)
        Task {
            await player.seek(to: target)
            refreshRate()
        }
    }

    private func setSeekCommands(enabled: Bool) {
        let center = MPRemoteCommandCenter.shared()
        center.skipForwardCommand.isEnabled = enabled
        center.skipBackwardCommand.isEnabled = enabled
        center.changePlaybackPositionCommand.isEnabled = enabled
    }

    private func setupCommands() {
        let center = MPRemoteCommandCenter.shared()

        center.playCommand.isEnabled = true
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in self?.player.play() }
            return .success
        }

        center.pauseCommand.isEnabled = true
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in self?.player.pause() }
            return .success
        }

        center.togglePlayPauseCommand.isEnabled = true
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if self.player.timeControlStatus == .paused {
                    self.player.play()
                } else {
                    self.player.pause()
                }
            }
            return .success
        }

        center.nextTrackCommand.isEnabled = true
        center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in self?.onNext?() }
            return .success
        }

        center.previousTrackCommand.isEnabled = true
        center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in self?.onPrevious?() }
            return .success
        }

        // Avançar e voltar 15 segundos (só para vídeos gravados)
        center.skipForwardCommand.preferredIntervals = [15]
        center.skipForwardCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.seek(to: self.player.currentTime().seconds + 15)
            }
            return .success
        }

        center.skipBackwardCommand.preferredIntervals = [15]
        center.skipBackwardCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.seek(to: self.player.currentTime().seconds - 15)
            }
            return .success
        }

        // Arrastar a barra de progresso na tela de bloqueio
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let event = event as? MPChangePlaybackPositionCommandEvent else {
                return .commandFailed
            }
            let position = event.positionTime
            Task { @MainActor [weak self] in self?.seek(to: position) }
            return .success
        }

        // Começa como canal ao vivo: sem avançar, voltar ou arrastar
        setSeekCommands(enabled: false)
        center.seekForwardCommand.isEnabled = false
        center.seekBackwardCommand.isEnabled = false
    }

    nonisolated static func makeArtwork(_ image: UIImage) -> MPMediaItemArtwork {
        MPMediaItemArtwork(boundsSize: image.size) { _ in image }
    }
}
