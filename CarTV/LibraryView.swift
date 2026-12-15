import SwiftUI

// Aba Biblioteca: vídeos trazidos do iPhone, tocando no mesmo player da aba Canais
struct LibraryView: View {
    let playback: PlaybackCenter
    let library: LocalLibrary
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    private var isWide: Bool { verticalSizeClass == .compact }

    var body: some View {
        NavigationStack {
            Group {
                if isWide {
                    HStack(alignment: .top, spacing: 0) {
                        ScrollView {
                            LibraryPlayerHeader(playback: playback)
                                .padding(.leading)
                        }
                        .scrollBounceBehavior(.basedOnSize)
                        .frame(maxWidth: .infinity)

                        videos
                            .padding(.top, 8)
                            .frame(maxWidth: .infinity)
                    }
                } else {
                    VStack(spacing: 0) {
                        LibraryPlayerHeader(playback: playback)
                            .padding(.horizontal)
                        videos
                            .padding(.top, 12)
                    }
                }
            }
            .navigationTitle("Biblioteca")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var videos: some View {
        LocalVideosList(library: library, playingID: playback.localVideo?.id) { video in
            playback.play(video)
        }
    }
}

// Player e o que está tocando agora (vídeo local ou canal ao vivo)
struct LibraryPlayerHeader: View {
    let playback: PlaybackCenter

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            PlayerSurface(player: playback.player)
                .padding(.top, 8)

            if let message = playback.errorMessage {
                PlaybackErrorBanner(message: message) { playback.step(by: 1) }
            }

            if let video = playback.localVideo {
                Label(video.title, systemImage: "film")
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
            } else if let channel = playback.channel {
                HStack(spacing: 8) {
                    LiveBadge()
                    Text(channel.name)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
