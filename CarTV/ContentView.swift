import SwiftUI
import AVKit

enum ListMode: String, CaseIterable {
    case all = "Todos"
    case favorites = "Favoritos"
    case recent = "Recentes"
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
                            mode == item ? AnyShapeStyle(Brand.gradient) : AnyShapeStyle(Color(.secondarySystemBackground)),
                            in: Capsule()
                        )
                        // O degradê é escuro nos dois temas, então o texto branco fica legível
                        .foregroundStyle(mode == item ? Color.white : Color.primary)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(mode == item ? .isSelected : [])
            }
        }
    }
}

// Faixa de grupos que rola para o lado, acima da lista
struct GroupChips: View {
    let groups: [String]
    @Binding var selected: String?

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                chip("Todos os grupos", isOn: selected == nil) { selected = nil }
                ForEach(groups, id: \.self) { group in
                    chip(GroupNames.label(group), isOn: selected == group) {
                        selected = (selected == group) ? nil : group
                    }
                }
            }
            .padding(.horizontal)
        }
        .scrollIndicators(.hidden)
    }

    private func chip(_ title: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(.snappy) { action() }
        } label: {
            Text(title)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .foregroundStyle(isOn ? Color.accentColor : Color.secondary)
                .background(isOn ? Color.accentColor.opacity(0.15) : Color.clear, in: Capsule())
                .overlay(
                    Capsule().strokeBorder(isOn ? Color.accentColor : Color(.separator), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

// Cartão abaixo do player: canal, programa atual e próximo
struct NowPlayingCard: View {
    let epg: EPGStore
    let channel: Channel
    let isFavorite: Bool
    let onToggleFavorite: () -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let now = epg.current(for: channel, at: context.date)
            let next = epg.next(for: channel, at: context.date)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    LiveBadge()
                    Text(channel.name)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Button(action: onToggleFavorite) {
                        Label(isFavorite ? "Remover dos favoritos" : "Favoritar",
                              systemImage: isFavorite ? "star.fill" : "star")
                            .labelStyle(.iconOnly)
                            .font(.body)
                            .foregroundStyle(isFavorite ? Color("FavoriteColor") : Color.secondary)
                            .contentTransition(.symbolEffect(.replace))
                    }
                    .buttonStyle(.plain)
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
    let epg: EPGStore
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
                            BrandProgressBar(value: now.progress(at: context.date))
                                .padding(.top, 2)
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
                Image(systemName: "star.fill").foregroundStyle(Color("FavoriteColor"))
            }
            if isSelected {
                Image(systemName: "waveform")
                    .foregroundStyle(Brand.gradient)
                    .symbolEffect(.variableColor.iterative, options: .repeating)
            }
        }
        // O VoiceOver lê o cartão como uma frase só
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(accessibilityText))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(.secondarySystemBackground))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Brand.gradient, lineWidth: isSelected ? 2 : 0)
        )
        .opacity(isOffline ? 0.5 : 1)
        .contentShape(Rectangle())
    }

    private var accessibilityText: String {
        var parts = [channel.name]
        if let now = epg.current(for: channel) {
            parts.append("Agora: \(now.title)")
        } else {
            parts.append(channel.groupLabel)
        }
        if isFavorite { parts.append("Favorito") }
        if isOffline { parts.append("Fora do ar") }
        if isSelected { parts.append("Tocando agora") }
        return parts.joined(separator: ", ")
    }

    // Fundo claro para os logos escuros aparecerem também no tema escuro
    private var logo: some View {
        AsyncImage(url: channel.logo) { image in
            image.resizable().scaledToFit().padding(5)
        } placeholder: {
            Image(systemName: "tv").foregroundStyle(.secondary)
        }
        .frame(width: 52, height: 52)
        .background(Color("LogoPlateColor"),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

struct ContentView: View {
    let playback: PlaybackCenter
    @State private var store = PlaylistStore()
    @State private var library = LibraryStore()
    @State private var epg = EPGStore()
    @State private var checker = ChannelChecker()
    @AppStorage("hideOffline") private var hideOffline = true
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @State private var search = ""
    @State private var selectedGroup: String?
    @State private var mode: ListMode = .all
    @State private var showSettings = false
    @State private var didStart = false

    // iPhone deitado: player à esquerda, lista à direita
    private var isWide: Bool { verticalSizeClass == .compact }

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
            // Busca por dicionário em vez de percorrer a lista toda para cada item do histórico
            let byID = Dictionary(store.channels.map { ($0.id, $0) },
                                  uniquingKeysWith: { first, _ in first })
            return library.historyIDs.compactMap { byID[$0] }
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

    var body: some View {
        NavigationStack {
            Group {
                if isWide {
                    HStack(alignment: .top, spacing: 0) {
                        ScrollView {
                            VStack(spacing: 0) {
                                PlayerSurface(player: playback.player)
                                    .padding(.top, 8)
                                NowPlayingSection(playback: playback, epg: epg, library: library)
                            }
                            .padding(.leading)
                        }
                        .scrollBounceBehavior(.basedOnSize)
                        .frame(maxWidth: .infinity)

                        VStack(spacing: 0) {
                            BrowseHeader(mode: $mode, groups: store.groups, selectedGroup: $selectedGroup)
                            CheckerBar(checker: checker)
                            content
                        }
                        .frame(maxWidth: .infinity)
                    }
                } else {
                    VStack(spacing: 0) {
                        PlayerSurface(player: playback.player)
                            .padding(.horizontal)
                            .padding(.top, 8)
                        NowPlayingSection(playback: playback, epg: epg, library: library)
                            .padding(.horizontal)
                        BrowseHeader(mode: $mode, groups: store.groups, selectedGroup: $selectedGroup)
                        CheckerBar(checker: checker)
                        content
                    }
                }
            }
            .navigationTitle("ZomeTV")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $search, prompt: "Buscar canais")
            // Deitado, a busca vira um botão para sobrar altura para o player
            .searchToolbarBehavior(isWide ? .minimize : .automatic)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Button("Verificar canais agora") {
                            checker.check(store.channels)
                        }
                        Toggle("Ocultar fora do ar (\(offlineCount))", isOn: $hideOffline)
                    } label: {
                        Label("Opções dos canais", systemImage: "line.3.horizontal.decrease.circle")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSettings = true } label: {
                        Label("Playlists", systemImage: "gearshape")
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
            playback.stepChannels = { offset in stepChannel(by: offset) }
            playback.onChannelStatus = { id, offline in checker.setOffline(id: id, offline) }
            playback.start()

            Task {
                await store.load()
                if let first = store.channels.first { play(first) }
            }
        }
        .onChange(of: store.channels) { _, _ in
            Task { await loadEPG() }
        }
        .onChange(of: store.groups) { _, groups in
            // O grupo escolhido sumiu depois de trocar de playlist
            if let group = selectedGroup, !groups.contains(group) { selectedGroup = nil }
        }
    }

    // Lista de canais ou, quando não há o que mostrar, a explicação do motivo.
    // A lista filtrada é calculada uma vez só por atualização.
    @ViewBuilder
    private var content: some View {
        let channels = filtered
        if store.isLoading {
            ProgressView("Carregando playlist...")
                .frame(maxHeight: .infinity)
        } else if let error = store.errorMessage {
            ContentUnavailableView {
                Label("Não foi possível carregar a playlist",
                      systemImage: "exclamationmark.triangle")
            } description: {
                Text(error)
            } actions: {
                Button("Tentar de novo") {
                    Task {
                        await store.load()
                        await loadEPG()
                    }
                }
                .buttonStyle(.borderedProminent)
                Button("Abrir playlists") { showSettings = true }
            }
        } else if channels.isEmpty {
            ChannelEmptyState(
                search: search,
                mode: mode,
                hasGroup: selectedGroup != nil,
                canShowOffline: hideOffline && offlineCount > 0,
                onShowAllGroups: { selectedGroup = nil },
                onShowOffline: { hideOffline = false }
            )
        } else {
            ChannelList(
                channels: channels,
                selectedID: playback.channel?.id,
                epg: epg,
                library: library,
                checker: checker,
                onPlay: play,
                onRefresh: {
                    await store.load()
                    await loadEPG()
                }
            )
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

    func play(_ channel: Channel) {
        library.addToHistory(channel)
        playback.play(channel, subtitle: epg.current(for: channel)?.title ?? channel.groupLabel)
    }

    // Próximo ou anterior entre os canais da lista atual, pulando os fora do ar
    func stepChannel(by offset: Int) {
        let list = baseChannels.filter { matchesFilters($0) }
        guard !list.isEmpty else { return }

        var index = list.firstIndex { $0.id == playback.channel?.id } ?? (offset > 0 ? -1 : 0)
        for _ in 0..<list.count {
            index = (index + offset + list.count) % list.count
            if !checker.isOffline(list[index]) {
                play(list[index])
                return
            }
        }
    }
}

// MARK: - Partes da tela de canais
// Cada parte é uma view própria: quando algo muda, só a parte que usa aquele dado é redesenhada.

// Aviso de erro e cartão do que está tocando
struct NowPlayingSection: View {
    let playback: PlaybackCenter
    let epg: EPGStore
    let library: LibraryStore

    var body: some View {
        if let message = playback.errorMessage {
            PlaybackErrorBanner(message: message) { playback.step(by: 1) }
                .padding(.top, 10)
        }
        if let channel = playback.channel {
            NowPlayingCard(
                epg: epg,
                channel: channel,
                isFavorite: library.isFavorite(channel),
                onToggleFavorite: { library.toggleFavorite(channel) }
            )
            .padding(.top, 10)
        } else if let video = playback.localVideo {
            HStack(spacing: 8) {
                Image(systemName: "film")
                    .foregroundStyle(Color.accentColor)
                    .accessibilityHidden(true)
                Text(video.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Spacer()
            }
            .padding(.top, 10)
        }
    }
}

// Modos (Todos, Favoritos, Recentes) e a faixa de grupos
struct BrowseHeader: View {
    @Binding var mode: ListMode
    let groups: [String]
    @Binding var selectedGroup: String?

    var body: some View {
        VStack(spacing: 8) {
            ModeChips(mode: $mode)
                .padding(.horizontal)
            if groups.count > 1 {
                GroupChips(groups: groups, selected: $selectedGroup)
            }
        }
        .padding(.vertical, 10)
    }
}

// Progresso da verificação de canais (muda muitas vezes por segundo enquanto verifica)
struct CheckerBar: View {
    let checker: ChannelChecker

    var body: some View {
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
}

// O que mostrar quando a lista fica vazia
struct ChannelEmptyState: View {
    let search: String
    let mode: ListMode
    let hasGroup: Bool
    let canShowOffline: Bool
    let onShowAllGroups: () -> Void
    let onShowOffline: () -> Void

    var body: some View {
        if !search.isEmpty {
            ContentUnavailableView.search(text: search)
        } else if mode == .favorites {
            ContentUnavailableView(
                "Nenhum favorito ainda",
                systemImage: "star",
                description: Text("Toque e segure um canal e escolha Favoritar, ou toque na estrela ao lado do canal que está tocando.")
            )
        } else if mode == .recent {
            ContentUnavailableView(
                "Nada assistido ainda",
                systemImage: "clock",
                description: Text("Os canais que você assistir vão aparecer aqui.")
            )
        } else {
            ContentUnavailableView {
                Label("Nenhum canal para mostrar", systemImage: "tv.slash")
            } description: {
                Text(hasGroup
                     ? "Não há canais disponíveis neste grupo."
                     : "Todos os canais estão ocultos ou fora do ar.")
            } actions: {
                if hasGroup {
                    Button("Mostrar todos os grupos", action: onShowAllGroups)
                        .buttonStyle(.borderedProminent)
                }
                if canShowOffline {
                    Button("Mostrar canais fora do ar", action: onShowOffline)
                }
            }
        }
    }
}

// A lista de canais
struct ChannelList: View {
    let channels: [Channel]
    let selectedID: String?
    let epg: EPGStore
    let library: LibraryStore
    let checker: ChannelChecker
    let onPlay: (Channel) -> Void
    let onRefresh: () async -> Void

    // Âmbar escuro fixo: o ícone branco do botão fica legível nos dois temas
    private static let favoriteTint = Color(red: 0xA1 / 255, green: 0x62 / 255, blue: 0x07 / 255)

    var body: some View {
        List(channels) { channel in
            let isFavorite = library.isFavorite(channel)
            Button { onPlay(channel) } label: {
                ChannelRow(
                    channel: channel,
                    epg: epg,
                    isFavorite: isFavorite,
                    isOffline: checker.isOffline(channel),
                    isSelected: channel.id == selectedID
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
                    Label(isFavorite ? "Remover" : "Favoritar",
                          systemImage: isFavorite ? "star.slash" : "star")
                }
                .tint(Self.favoriteTint)
            }
            // Toque longo: outro caminho para favoritar, além de deslizar
            .contextMenu {
                Button { onPlay(channel) } label: {
                    Label("Assistir", systemImage: "play.fill")
                }
                Button {
                    library.toggleFavorite(channel)
                } label: {
                    Label(isFavorite ? "Remover dos favoritos" : "Favoritar",
                          systemImage: isFavorite ? "star.slash" : "star")
                }
            }
        }
        .listStyle(.plain)
        .refreshable { await onRefresh() }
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
