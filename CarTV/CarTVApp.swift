import SwiftUI

@main
struct CarTVApp: App {
    var body: some Scene {
        WindowGroup {
            TabView {
                ContentView()
                    .tabItem { Label("Canais", systemImage: "tv") }

                BrowserView()
                    .tabItem { Label("Navegador", systemImage: "safari") }
            }
        }
    }
}
