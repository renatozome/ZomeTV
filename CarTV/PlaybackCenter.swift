import SwiftUI
import AVKit
import Combine

// Um único player para o app todo: as abas Canais e Biblioteca mostram e controlam o mesmo vídeo
@Observable
final class PlaybackCenter {
    let player = AVPlayer()
    let localLibrary: LocalLibrary

    private(set) var channel: Channel?
    private(set) var localVideo: LocalVideo?
    var errorMessage: String?

    // A aba Canais informa como andar entre canais e o que fazer quando um canal cai
    @ObservationIgnored var stepChannels: ((Int) -> Void)?
    @ObservationIgnored var onChannelStatus: ((_ channelID: String, _ offline: Bool) -> Void)?

    @ObservationIgnored private var nowPlaying: NowPlayingManager?
    @ObservationIgnored private var itemObserver: NSKeyValueObservation?
    @ObservationIgnored private var endObserver: AnyCancellable?
    @ObservationIgnored private var didStart = false

    init(localLibrary: LocalLibrary) {
        self.localLibrary = localLibrary
    }

    func start() {
        guard !didStart else { return }
        didStart = true
        configureAudio()

        let manager = NowPlayingManager(player: player)
        manager.onNext = { [weak self] in self?.step(by: 1) }
        manager.onPrevious = { [weak self] in self?.step(by: -1) }
        nowPlaying = manager

        // Canal que cai no meio da transmissão
        endObserver = NotificationCenter.default
            .publisher(for: AVPlayerItem.failedToPlayToEndTimeNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] note in
                MainActor.assumeIsolated {
                    guard let self,
                          let item = note.object as? AVPlayerItem,
                          item === self.player.currentItem,
                          let channel = self.channel else { return }
                    self.onChannelStatus?(channel.id, true)
                    self.errorMessage = "A transmissão deste canal caiu e ele foi marcado como fora do ar."
                }
            }
    }

    func play(_ channel: Channel, subtitle: String?) {
        self.channel = channel
        localVideo = nil
        errorMessage = nil

        let item = AVPlayerItem(url: channel.url)
        let channelID = channel.id
        itemObserver = item.observe(\.status, options: [.new]) { [weak self] observed, _ in
            let status = observed.status
            guard let center = self else { return }
            Task { @MainActor in
                guard center.channel?.id == channelID else { return }
                switch status {
                case .failed:
                    center.onChannelStatus?(channelID, true)
                    center.errorMessage = "Este canal não está respondendo e foi marcado como fora do ar."
                case .readyToPlay:
                    center.onChannelStatus?(channelID, false)
                    center.errorMessage = nil
                default:
                    break
                }
            }
        }
        player.replaceCurrentItem(with: item)
        player.play()

        nowPlaying?.update(title: channel.name, subtitle: subtitle, logo: channel.logo)
    }

    func play(_ video: LocalVideo) {
        channel = nil
        localVideo = video
        errorMessage = nil

        let item = AVPlayerItem(url: video.url)
        let videoID = video.id
        itemObserver = item.observe(\.status, options: [.new]) { [weak self] observed, _ in
            let status = observed.status
            guard let center = self else { return }
            Task { @MainActor in
                guard center.localVideo?.id == videoID else { return }
                if status == .failed {
                    center.errorMessage = "Não foi possível abrir este vídeo."
                }
            }
        }
        player.replaceCurrentItem(with: item)
        player.play()

        nowPlaying?.update(
            title: video.title,
            subtitle: "Vídeo local",
            logo: nil,
            isLive: false,
            duration: video.duration
        )
    }

    // Próximo ou anterior: entre vídeos locais ou entre canais, conforme o que está tocando
    func step(by offset: Int) {
        if let current = localVideo {
            let list = localLibrary.videos
            guard !list.isEmpty else { return }
            let index = list.firstIndex { $0.id == current.id } ?? 0
            play(list[(index + offset + list.count) % list.count])
            return
        }
        stepChannels?(offset)
    }

    // Roda em segundo plano para não travar a tela
    private func configureAudio() {
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let session = AVAudioSession.sharedInstance()
                try session.setCategory(.playback, mode: .moviePlayback)
                try session.setActive(true)
            } catch {
                print("Erro de áudio: \(error)")
            }
        }
    }
}

// O player com cantos arredondados, usado no topo das abas Canais e Biblioteca
struct PlayerSurface: View {
    let player: AVPlayer

    var body: some View {
        PlayerView(player: player)
            .aspectRatio(16/9, contentMode: .fit)
            .background(Color.black)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: .black.opacity(0.25), radius: 12, y: 6)
    }
}

// Aviso quando o canal ou vídeo não abre
struct PlaybackErrorBanner: View {
    let message: String
    let onNext: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
                .accessibilityHidden(true)
            Text(message)
                .font(.caption)
            Spacer()
            Button("Próximo", action: onNext)
                .font(.caption.bold())
        }
        .padding(10)
        .background(Color.orange.opacity(0.15),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
