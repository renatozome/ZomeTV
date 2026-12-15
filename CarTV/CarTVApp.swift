import SwiftUI

@main
struct CarTVApp: App {
    @State private var localLibrary: LocalLibrary
    @State private var playback: PlaybackCenter
    @AppStorage("appearance") private var appearance: AppAppearance = .dark

    init() {
        let library = LocalLibrary()
        _localLibrary = State(initialValue: library)
        _playback = State(initialValue: PlaybackCenter(localLibrary: library))
    }

    var body: some Scene {
        WindowGroup {
            TabView {
                ContentView(playback: playback)
                    .tabItem { Label("Canais", systemImage: "tv") }

                LibraryView(playback: playback, library: localLibrary)
                    .tabItem { Label("Biblioteca", systemImage: "film.stack") }

                BrowserView()
                    .tabItem { Label("Navegador", systemImage: "safari") }
            }
            .tint(Brand.accent)
            .preferredColorScheme(appearance.colorScheme)
        }
    }
}
