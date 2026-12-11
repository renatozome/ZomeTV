import SwiftUI
import AVKit

enum ListMode: String, CaseIterable {
    case all = "Todos"
    case favorites = "Favoritos"
    case recent = "Recentes"
}

// Linha "Agora / Depois" abaixo do player
struct NowNextBar: View {
    @ObservedObject var epg: EPGStore
    let channel: Channel

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let now = epg.current(for: channel, at: context.date)
            let next = epg.next(for: channel, at: context.date)
            if now != nil || next != nil {
                VStack(alignment: .leading, spacing: 2) {
                    if let now {
                        Text("Agora: \(now.title) (\(now.timeRange))")
                            .font(.subheadline.bold())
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
                .padding(.horizontal)
                .padding(.top, 8)
            }
        }
    }
}

struct ContentView: View {
    @StateObject private var store = PlaylistStore()
    @StateObject private var library = LibraryStore()
    @StateObject private var epg = EPGStore()
    @StateObject private var checker = ChannelChecker()
    @AppStorage("hideOffline") private var hideOffline = true
    @State private var selected: Channel?
    @State private var search = ""
    @State private var selectedGroup: String?
    @State private var mode: ListMode = .all
    @State private var showSettings = false
    @State private var player = AVPlayer()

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
        }
    }

    var filtered: [Channel] {
        baseChannels.filter { channel in
            let matchesGroup = selectedGroup.map { channel.categories.contains($0) } ?? true
            let matchesSearch = search.isEmpty
                || channel.name.localizedCaseInsensitiveContains(search)
            let isVisible = !(hideOffline && checker.isOffline(channel))
            return matchesGroup && matchesSearch && isVisible
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                PlayerView(player: player)
                    .aspectRatio(16/9, contentMode: .fit)
                    .background(Color.black)

                if let selected {
                    NowNextBar(epg: epg, channel: selected)
                }

                Picker("Lista", selection: $mode) {
                    ForEach(ListMode.allCases, id: \.self) { Text($0.rawValue) }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.vertical, 8)

                if checker.isChecking {
                    VStack(spacing: 4) {
                        ProgressView(value: checker.progress)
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

                if store.isLoading {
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
                            HStack {
                                AsyncImage(url: channel.logo) { image in
                                    image.resizable().scaledToFit()
                                } placeholder: {
                                    Image(systemName: "tv")
                                }
                                .frame(width: 40, height: 40)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(channel.name)

                                    TimelineView(.periodic(from: .now, by: 60)) { context in
                                        if let now = epg.current(for: channel, at: context.date) {
                                            VStack(alignment: .leading, spacing: 3) {
                                                Text(now.title)
                                                    .font(.caption)
                                                    .foregroundStyle(.secondary)
                                                    .lineLimit(1)
                                                ProgressView(value: now.progress(at: context.date))
                                            }
                                        } else {
                                            Text(channel.groupLabel)
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                                .lineLimit(1)
                                        }
                                    }
                                }
                                Spacer()
                                if checker.isOffline(channel) {
                                    Image(systemName: "wifi.slash")
                                        .foregroundStyle(.secondary)
                                }
                                if library.isFavorite(channel) {
                                    Image(systemName: "star.fill")
                                        .foregroundStyle(.yellow)
                                }
                                if channel == selected {
                                    Image(systemName: "play.fill")
                                }
                            }
                            .opacity(checker.isOffline(channel) ? 0.5 : 1)
                        }
                        .foregroundStyle(.primary)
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
                    .refreshable {
                        await store.load()
                        await loadEPG()
                    }
                }
            }
            .navigationTitle(selectedGroup.map { GroupNames.label($0) } ?? "Canais")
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
            .sheet(isPresented: $showSettings) {
                SettingsView(store: store)
            }
        }
        .task {
            configureAudio()
            await store.load()
            if let first = store.channels.first { play(first) }
        }
        .onChange(of: store.channels) { _, _ in
            Task { await loadEPG() }
        }
    }

    func loadEPG() async {
        let ids = Set(store.channels.compactMap { $0.tvgID })
        if let url = store.epgURL {
            await epg.load(from: url, wanted: ids)
        } else if store.playlistURL.trimmingCharacters(in: .whitespaces).isEmpty {
            epg.loadSample(ids: ids)
        }
    }

    func configureAudio() {
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            print("Erro de áudio: \(error)")
        }
    }

    func play(_ channel: Channel) {
        selected = channel
        library.addToHistory(channel)
        player.replaceCurrentItem(with: AVPlayerItem(url: channel.url))
        player.play()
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
