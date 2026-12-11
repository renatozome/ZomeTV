import SwiftUI
import Combine

@MainActor
class LibraryStore: ObservableObject {
    @Published private(set) var favoriteIDs: Set<String>
    @Published private(set) var historyIDs: [String]

    init() {
        favoriteIDs = Set(UserDefaults.standard.stringArray(forKey: "favoriteIDs") ?? [])
        historyIDs = UserDefaults.standard.stringArray(forKey: "historyIDs") ?? []
    }

    func isFavorite(_ channel: Channel) -> Bool {
        favoriteIDs.contains(channel.id)
    }

    func toggleFavorite(_ channel: Channel) {
        if favoriteIDs.contains(channel.id) {
            favoriteIDs.remove(channel.id)
        } else {
            favoriteIDs.insert(channel.id)
        }
        UserDefaults.standard.set(Array(favoriteIDs), forKey: "favoriteIDs")
    }

    func addToHistory(_ channel: Channel) {
        historyIDs.removeAll { $0 == channel.id }   // evita repetido
        historyIDs.insert(channel.id, at: 0)        // mais recente primeiro
        if historyIDs.count > 30 {
            historyIDs = Array(historyIDs.prefix(30))
        }
        UserDefaults.standard.set(historyIDs, forKey: "historyIDs")
    }
}
