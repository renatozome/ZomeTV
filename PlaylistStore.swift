import Foundation
import Combine

struct PlaylistSource: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var url: String
    var epg: String = ""
    var enabled: Bool = true
}

struct PlaylistPreset: Identifiable {
    let name: String
    let url: String
    let note: String
    var id: String { url }
}

// Cópia das playlists no aparelho, para o app funcionar sem internet
enum PlaylistCache {
    static let folder: URL = {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("Playlists", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    static func file(for id: UUID) -> URL {
        folder.appendingPathComponent("\(id.uuidString).m3u")
    }

    static func save(_ text: String, for id: UUID) {
        try? text.write(to: file(for: id), atomically: true, encoding: .utf8)
    }

    static func read(for id: UUID) -> String? {
        try? String(contentsOf: file(for: id), encoding: .utf8)
    }
}

@MainActor
class PlaylistStore: ObservableObject {
    @Published var channels: [Channel] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var epgURLs: [URL] = []
    @Published var status: [UUID: String] = [:]   // resultado de cada playlist
    @Published var needsReload = false

    @Published var sources: [PlaylistSource] {
        didSet {
            needsReload = true
            save()
        }
    }

    static let presets: [PlaylistPreset] = [
        PlaylistPreset(name: "Brasil",
                       url: "https://iptv-org.github.io/iptv/countries/br.m3u",
                       note: "Canais do Brasil"),
        PlaylistPreset(name: "Português (todos os países)",
                       url: "https://iptv-org.github.io/iptv/languages/por.m3u",
                       note: "Inclui outros países de língua portuguesa")
    ]

    init() {
        if let data = UserDefaults.standard.data(forKey: "playlists"),
           let saved = try? JSONDecoder().decode([PlaylistSource].self, from: data) {
            sources = saved
        } else if let old = UserDefaults.standard.string(forKey: "playlistURL"), !old.isEmpty {
            // Migra a playlist única da versão anterior
            sources = [PlaylistSource(
                name: "Minha playlist",
                url: old,
                epg: UserDefaults.standard.string(forKey: "epgOverride") ?? ""
            )]
        } else {
            sources = []
        }
        save()
    }

    var groups: [String] {
        Array(Set(channels.flatMap { $0.categories }))
            .sorted { GroupNames.label($0) < GroupNames.label($1) }
    }

    var activeSources: [PlaylistSource] {
        sources.filter { $0.enabled && !$0.url.trimmingCharacters(in: .whitespaces).isEmpty }
    }

    // Sem nenhuma playlist ativa, o app usa a playlist de exemplo
    var usingSample: Bool { activeSources.isEmpty }

    func load() async {
        needsReload = false
        let active = activeSources

        guard !active.isEmpty else {
            channels = M3UParser.parse(sampleM3U)
            epgURLs = []
            status = [:]
            errorMessage = nil
            return
        }

        isLoading = true
        errorMessage = nil

        var all: [Channel] = []
        var seenStreams = Set<String>()
        var epgs: [URL] = []
        var newStatus: [UUID: String] = [:]

        for source in active {
            let address = source.url.trimmingCharacters(in: .whitespaces)
            guard let url = URL(string: address) else {
                newStatus[source.id] = "Endereço inválido"
                continue
            }

            // Primeiro tenta baixar; se falhar, usa a cópia salva no aparelho
            var downloaded: String?
            var usedCache = false
            do {
                let request = URLRequest(url: url, timeoutInterval: 15)
                let (data, response) = try await URLSession.shared.data(for: request)
                if let http = response as? HTTPURLResponse,
                   !(200..<300).contains(http.statusCode) {
                    throw URLError(.badServerResponse)
                }
                downloaded = String(decoding: data, as: UTF8.self)
            } catch {
                if let cached = PlaylistCache.read(for: source.id) {
                    downloaded = cached
                    usedCache = true
                } else {
                    newStatus[source.id] = "Falhou: \(error.localizedDescription)"
                    continue
                }
            }

            guard let text = downloaded else { continue }
            let result = M3UParser.parse(text)
            if result.isEmpty {
                newStatus[source.id] = "Nenhum canal encontrado"
                continue
            }
            if !usedCache { PlaylistCache.save(text, for: source.id) }

            var added = 0
            for channel in result {
                if seenStreams.insert(channel.url.absoluteString).inserted {
                    all.append(channel)
                    added += 1
                }
            }
            let repeated = result.count - added
            var line = repeated > 0
                ? "\(result.count) canais (\(repeated) repetidos)"
                : "\(result.count) canais"
            if usedCache { line += " · sem conexão, usando cópia salva" }
            newStatus[source.id] = line

            let manual = source.epg.trimmingCharacters(in: .whitespaces)
            let epg = manual.isEmpty ? M3UParser.epgURL(in: text) : URL(string: manual)
            if let epg, !epgs.contains(epg) { epgs.append(epg) }
        }

        status = newStatus
        epgURLs = epgs
        if all.isEmpty {
            errorMessage = "Nenhum canal carregado. Confira as playlists nas configurações (engrenagem)."
        } else {
            channels = all
        }
        isLoading = false
    }

    private func save() {
        if let data = try? JSONEncoder().encode(sources) {
            UserDefaults.standard.set(data, forKey: "playlists")
        }
    }
}
