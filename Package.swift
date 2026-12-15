// swift-tools-version: 6.2

// Pacote Swift do ZomeTV, usado pelo xtool para compilar e instalar o app
// no iPhone sem o Xcode. Usa os mesmos arquivos de código do projeto do Xcode.

import PackageDescription

let package = Package(
    name: "ZomeTV",
    defaultLocalization: "pt-BR",
    platforms: [
        .iOS("27.2"),
    ],
    products: [
        // O xtool espera exatamente uma biblioteca, que representa o app.
        .library(name: "ZomeTV", targets: ["ZomeTV"]),
    ],
    targets: [
        .target(
            name: "ZomeTV",
            path: ".",
            // Tudo o que não é código fica de fora (o pacote fica na raiz do repositório)
            exclude: [
                "CarTV.xcodeproj",
                "XtoolSupport",
                "xtool",
                "xtool.yml",
                "docs",
                "README.md",
                "LICENSE",
                "CarTV/Info.plist",
                "CarTV/Assets.xcassets",
                "CarTV/LaunchScreen.storyboard",
            ],
            sources: [
                "CarTV",
                "BrowserView.swift",
                "ChannelChecker.swift",
                "GroupNames.swift",
                "PlaylistStore.swift",
                "SettingsView.swift",
            ],
            // As mesmas regras de concorrência do projeto do Xcode
            swiftSettings: [
                .swiftLanguageMode(.v5),
                .defaultIsolation(MainActor.self),
                .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
                .enableUpcomingFeature("InferIsolatedConformances"),
                .enableUpcomingFeature("InferSendableFromCaptures"),
                .enableUpcomingFeature("GlobalActorIsolatedTypesUsability"),
                .enableUpcomingFeature("DisableOutwardActorInference"),
                .enableUpcomingFeature("MemberImportVisibility"),
            ]
        ),
    ]
)
