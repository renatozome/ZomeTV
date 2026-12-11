import SwiftUI
import Combine

struct Site: Identifiable, Codable, Hashable {
    var id = UUID()
    var title: String
    var url: String

    var host: String {
        URL(string: url)?.host?.replacingOccurrences(of: "www.", with: "") ?? url
    }
}

@MainActor
final class SiteStore: ObservableObject {
    @Published var sites: [Site] {
        didSet { save() }
    }

    init() {
        if let data = UserDefaults.standard.data(forKey: "sites"),
           let saved = try? JSONDecoder().decode([Site].self, from: data) {
            sites = saved
        } else {
            sites = [
                Site(title: "YouTube", url: "https://www.youtube.com"),
                Site(title: "Google", url: "https://www.google.com"),
                Site(title: "Wikipedia", url: "https://www.wikipedia.org"),
                Site(title: "G1", url: "https://g1.globo.com")
            ]
        }
    }

    func add(title: String, url: String) {
        var clean = url.trimmingCharacters(in: .whitespaces)
        guard !clean.isEmpty else { return }
        if !clean.hasPrefix("http://") && !clean.hasPrefix("https://") {
            clean = "https://" + clean
        }
        let name = title.trimmingCharacters(in: .whitespaces)
        let site = Site(title: name.isEmpty ? (URL(string: clean)?.host ?? clean) : name,
                        url: clean)
        sites.append(site)
    }

    func remove(_ site: Site) {
        sites.removeAll { $0.id == site.id }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(sites) {
            UserDefaults.standard.set(data, forKey: "sites")
        }
    }
}
