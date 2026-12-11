import Foundation
import Combine

@MainActor
class PlaylistStore: ObservableObject {
    @Published var channels: [Channel] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var epgURL: URL?

    @Published var playlistURL: String {
        didSet { UserDefaults.standard.set(playlistURL, forKey: "playlistURL") }
    }

    // Link de EPG digitado manualmente (opcional)
    @Published var epgOverride: String {
        didSet { UserDefaults.standard.set(epgOverride, forKey: "epgOverride") }
    }

    init() {
        playlistURL = UserDefaults.standard.string(forKey: "playlistURL") ?? ""
        epgOverride = UserDefaults.standard.string(forKey: "epgOverride") ?? ""
    }

    var groups: [String] {
        Array(Set(channels.flatMap { $0.categories }))
            .sorted { GroupNames.label($0) < GroupNames.label($1) }
    }

    func load() async {
        let clean = playlistURL.trimmingCharacters(in: .whitespaces)

        // Sem link salvo: usa a playlist de exemplo
        guard !clean.isEmpty, let url = URL(string: clean) else {
            channels = M3UParser.parse(sampleM3U)
            epgURL = nil
            return
        }

        isLoading = true
        errorMessage = nil
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            let text = String(decoding: data, as: UTF8.self)
            let result = M3UParser.parse(text)
            if result.isEmpty {
                errorMessage = "Nenhum canal encontrado nessa playlist."
            } else {
                channels = result
                let manual = epgOverride.trimmingCharacters(in: .whitespaces)
                epgURL = URL(string: manual) ?? M3UParser.epgURL(in: text)
            }
        } catch {
            errorMessage = "Não foi possível carregar: \(error.localizedDescription)"
        }
        isLoading = false
    }
}
