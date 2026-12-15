import SwiftUI
import AVKit
import Combine

enum ListMode: String, CaseIterable {
    case all = "Todos"
    case favorites = "Favoritos"
    case recent = "Recentes"
    case local = "Locais"
}

// Abas em formato de pílula
struct ModeChips: View {
    @Binding var mode: ListMode

    var body: some View {
        HStack(spacing: 8) {
            ForEach(ListMode.allCases, id: \.self) { item in
                Button {
                    withAnimation(.snappy) { mode = item }
                } label: {
                    Text(item.rawValue)
                        .font(.footnote.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .padding(.vertical, 9)
                        .frame(maxWidth: .infinity)
                        .background(
                            mode == item ? Color.accentColor : Color(.secondarySystemBackground),
                            in: Capsule()
                        )
                        .foregroundStyle(mode == item ? Color.white : Color.primary)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// Cartão abaixo do player: canal, programa atual e próximo
struct NowPlayingCard: View {
    @ObservedObject var epg: EPGStore
    let channel: Channel

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let now = epg.current(for: channel, at: context.date)
            let next = epg.next(for: channel, at: context.date)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text("AO VIVO")
                        .font(.caption2.weight(.heavy))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Color.red, in: Capsule())
                    Text(channel.name)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                }
                if let now {
                    Text("Agora: \(now.title) · \(now.timeRange)")
                        .font(.caption)
                        .lineLimit(1)
                }
                if let next {
                    Text("Depois: \(next.title) às \(next.startText)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// Cartão de cada canal na lista
struct ChannelRow: View {
    let channel: Channel
    @ObservedObject var epg: EPGStore
    let isFavorite: Bool
    let isOffline: Bool
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 12) {
            logo

            VStack(alignment: .leading, spacing: 3) {
                Text(channel.name)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)

                TimelineView(.periodic(from: .now, by: 60)) { context in
                    if let now = epg.current(for: channel, at: context.date) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(now.title)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            ProgressView(value: now.progress(at: context.date))
                                .tint(Color.accentColor)
                        }
                    } else {
                        Text(channel.groupLabel)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }

            Spacer(minLength: 4)

            if isOffline {
                Image(systemName: "wifi.slash").foregroundStyle(.secondary)
            }
            if isFavorite {
                Image(systemName: "star.fill").foregroundStyle(.yellow)
            }
            if isSelected {
                Image(systemName: "waveform").foregroundStyle(Color.accentColor)
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(.secondarySystemBackground))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.accentColor, lineWidth: isSelected ? 1.5 : 0)
        )
        .opacity(isOffline ? 0.5 : 1)
        .contentShape(Rectangle())
    }

    // Fundo claro para os logos escuros aparecerem também no tema escuro
    private var logo: some View {
        AsyncImage(url: channel.logo) { image in
            image.resizable().scaledToFit().padding(5)
        } placeholder: {
            Image(systemName: "tv").foregroundStyle(.secondary)
        }
        .frame(width: 52, height: 52)
        .background(Color.white.opacity(0.95),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

struct ContentView: View {
    @StateObject private var store = PlaylistStore()
    @StateObject private var library = LibraryStore()
    @StateObject private var epg = EPGStore()
    @StateObject private var checker = ChannelChecker()
    @StateObject private var localLibrary = LocalLibrary()
    @AppStorage("hideOffline") private var hideOffline = true
    @State private var selected: Channel?
    @State private var playingLocalID: UUID?
    @State private var search = ""
    @State private var selectedGroup: String?
    @State private var mode: ListMode = .all
    @State private var showSettings = false
    @State private var player = AVPlayer()
    @State private var nowPlaying: NowPlayingManager?
    @State private var didStart = false
    @State private var playbackError: String?
    @State private var itemObserver: NSKeyValueObservation?

    var offlineCount: Int {
        store.channels.filter { checker.isOffline($0) }.count
    }

    var baseChannels: [Channel] {
        switch mode {
        case .all:
            return store.channels
        case .favorites:
            return store.channels.filter { library.isFavorite($0) }
        case .recent:
            return library.historyIDs.compactMap { id in
                store.channels.first { $0.id == id }
            }
        case .local:
            return []
        }
    }

    // Grupo e busca (sem olhar se o canal está fora do ar)
    func matchesFilters(_ channel: Channel) -> Bool {
        let matchesGroup = selectedGroup.map { channel.categories.contains($0) } ?? true
        let matchesSearch = search.isEmpty
            || channel.name.localizedCaseInsensitiveContains(search)
        return matchesGroup && matchesSearch
    }

    var filtered: [Channel] {
        baseChannels.filter { channel in
            matchesFilters(channel) && !(hideOffline && checker.isOffline(channel))
        }
    }

    var playingLocalVideo: LocalVideo? {
        localLibrary.videos.first { $0.id == playingLocalID }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                PlayerView(player: player)
                    .aspectRatio(16/9, contentMode: .fit)
                    .background(Color.black)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .shadow(color: .black.opacity(0.25), radius: 12, y: 6)
                    .padding(.horizontal)
                    .padding(.top, 8)

                errorBanner
                nowCard

                ModeChips(mode: $mode)
                    .padding(.horizontal)
                    .padding(.vertical, 10)

                checkerBar

                content
            }
            .navigationTitle(selectedGroup.map { GroupNames.label($0) } ?? "ZomeTV")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $search)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Section("Canais") {
                            Button("Verificar canais agora") {
                                checker.check(store.channels)
                            }
                            Toggle("Ocultar fora do ar (\(offlineCount))", isOn: $hideOffline)
                        }
                        Section("Grupos") {
                            Button("Todos os grupos") { selectedGroup = nil }
                            ForEach(store.groups, id: \.self) { group in
                                Button(GroupNames.label(group)) { selectedGroup = group }
                            }
                        }
                    } label: {
                        Image(systemName: "line.3.horizontal.decrease.circle")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSettings = true } label: {
                        Image(systemName: "gearshape")
                    }
                }
            }
            .sheet(isPresented: $showSettings, onDismiss: {
                if store.needsReload { Task { await store.load() } }
            }) {
                SettingsView(store: store)
            }
        }
        .onAppear {
            guard !didStart else { return }
            didStart = true
            configureAudio()

            let manager = NowPlayingManager(player: player)
            manager.onNext = { stepChannel(by: 1) }
            manager.onPrevious = { stepChannel(by: -1) }
            nowPlaying = manager

            Task {
                await store.load()
                if let first = store.channels.first { play(first) }
            }
        }
        .onChange(of: store.channels) { _, _ in
            Task { await loadEPG() }
        }
        // Canal que cai no meio da transmissão
        .onReceive(NotificationCenter.default.publisher(for: AVPlayerItem.failedToPlayToEndTimeNotification)) { note in
            guard let item = note.object as? AVPlayerItem,
                  item === player.currentItem,
                  let selected else { return }
            checker.setOffline(id: selected.id, true)
            playbackError = "A transmissão deste canal caiu e ele foi marcado como fora do ar."
        }
    }

    // MARK: - Partes da tela

    @ViewBuilder
    private var errorBanner: some View {
        if let playbackError {
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                Text(playbackError)
                    .font(.caption)
                Spacer()
                Button("Próximo") { stepChannel(by: 1) }
                    .font(.caption.bold())
            }
            .padding(10)
            .background(Color.orange.opacity(0.15),
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .padding(.horizontal)
            .padding(.top, 10)
        }
    }

    @ViewBuilder
    private var nowCard: some View {
        if let selected {
            NowPlayingCard(epg: epg, channel: selected)
                .padding(.horizontal)
                .padding(.top, 10)
        } else if let video = playingLocalVideo {
            HStack(spacing: 8) {
                Image(systemName: "film")
                    .foregroundStyle(Color.accentColor)
                Text(video.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Spacer()
            }
            .padding(.horizontal)
            .padding(.top, 10)
        }
    }

    @ViewBuilder
    private var checkerBar: some View {
        if checker.isChecking {
            VStack(spacing: 4) {
                ProgressView(value: checker.progress)
                    .tint(Color.accentColor)
                HStack {
                    Text("Verificando canais… \(checker.checkedCount)/\(checker.totalCount)")
                    Spacer()
                    Button("Parar") { checker.cancel() }
                }
                .font(.caption)
            }
            .padding(.horizontal)
            .padding(.bottom, 6)
        }
    }

    @ViewBuilder
    private var content: some View {
        if mode == .local {
            LocalVideosList(library: localLibrary, playingID: playingLocalID) { video in
                playLocal(video)
            }
        } else if store.isLoading {
            ProgressView("Carregando playlist...")
                .frame(maxHeight: .infinity)
        } else if let error = store.errorMessage {
            Text(error)
                .foregroundStyle(.red)
                .multilineTextAlignment(.center)
                .padding()
                .frame(maxHeight: .infinity)
        } else if filtered.isEmpty && mode != .all {
            Text(mode == .favorites
                 ? "Nenhum favorito ainda.\nDeslize um canal para a esquerda e toque na estrela."
                 : "Você ainda não assistiu nenhum canal.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding()
                .frame(maxHeight: .infinity)
        } else {
            List(filtered) { channel in
                Button { play(channel) } label: {
                    ChannelRow(
                        channel: channel,
                        epg: epg,
                        isFavorite: library.isFavorite(channel),
                        isOffline: checker.isOffline(channel),
                        isSelected: channel == selected
                    )
                }
                .buttonStyle(.plain)
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
                .swipeActions(edge: .trailing) {
                    Button {
                        library.toggleFavorite(channel)
                    } label: {
                        Label(library.isFavorite(channel) ? "Remover" : "Favoritar",
                              systemImage: library.isFavorite(channel) ? "star.slash" : "star")
                    }
                    .tint(.yellow)
                }
            }
            .listStyle(.plain)
            .refreshable {
                await store.load()
                await loadEPG()
            }
        }
    }

    // MARK: - Lógica

    func loadEPG() async {
        let ids = Set(store.channels.compactMap { $0.tvgID })
        epg.clear()
        if store.usingSample {
            epg.loadSample(ids: ids)
        } else {
            for url in store.epgURLs {
                await epg.load(from: url, wanted: ids)
            }
        }
    }

    // Roda em segundo plano para não travar a tela
    func configureAudio() {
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

    func play(_ channel: Channel) {
        selected = channel
        playingLocalID = nil
        playbackError = nil
        library.addToHistory(channel)

        let item = AVPlayerItem(url: channel.url)
        watch(item, channelID: channel.id)
        player.replaceCurrentItem(with: item)
        player.play()

        nowPlaying?.update(
            title: channel.name,
            subtitle: epg.current(for: channel)?.title ?? channel.groupLabel,
            logo: channel.logo
        )
    }

    // Toca um vídeo da biblioteca local
    func playLocal(_ video: LocalVideo) {
        selected = nil
        playingLocalID = video.id
        playbackError = nil

        let item = AVPlayerItem(url: video.url)
        itemObserver = item.observe(\.status, options: [.new]) { observed, _ in
            let status = observed.status
            Task { @MainActor in
                guard playingLocalID == video.id else { return }
                if status == .failed {
                    playbackError = "Não foi possível abrir este vídeo."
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

    // Observa se o canal abriu ou falhou
    func watch(_ item: AVPlayerItem, channelID: String) {
        itemObserver = item.observe(\.status, options: [.new]) { observed, _ in
            let status = observed.status
            Task { @MainActor in
                guard selected?.id == channelID else { return }
                switch status {
                case .failed:
                    checker.setOffline(id: channelID, true)
                    playbackError = "Este canal não está respondendo e foi marcado como fora do ar."
                case .readyToPlay:
                    checker.setOffline(id: channelID, false)
                    playbackError = nil
                default:
                    break
                }
            }
        }
    }

    // Próximo ou anterior: entre vídeos locais ou entre canais, conforme o que está tocando
    func stepChannel(by offset: Int) {
        if let currentID = playingLocalID {
            let list = localLibrary.videos
            guard !list.isEmpty else { return }
            let index = list.firstIndex { $0.id == currentID } ?? 0
            playLocal(list[(index + offset + list.count) % list.count])
            return
        }

        let list = baseChannels.filter { matchesFilters($0) }
        guard !list.isEmpty else { return }

        var index = list.firstIndex { $0.id == selected?.id } ?? (offset > 0 ? -1 : 0)
        for _ in 0..<list.count {
            index = (index + offset + list.count) % list.count
            if !checker.isOffline(list[index]) {
                play(list[index])
                return
            }
        }
    }
}

// Playlist de exemplo com streams de teste da Apple
let sampleM3U = """
#EXTM3U
#EXTINF:-1 tvg-id="teste1" group-title="Teste",Apple Teste 1
https://devstreaming-cdn.apple.com/videos/streaming/examples/img_bipbop_adv_example_fmp4/master.m3u8
#EXTINF:-1 tvg-id="teste2" group-title="Teste",Apple Teste 2 (16:9)
https://devstreaming-cdn.apple.com/videos/streaming/examples/bipbop_16x9/bipbop_16x9_variant.m3u8
#EXTINF:-1 tvg-id="teste3" group-title="Teste",Apple Teste 3 (4:3)
https://devstreaming-cdn.apple.com/videos/streaming/examples/bipbop_4x3/bipbop_4x3_variant.m3u8
"""
