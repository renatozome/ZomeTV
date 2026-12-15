import SwiftUI
import UIKit

// Cores da marca, tiradas do ícone do app (índigo para violeta).
// As duas pontas são escuras o bastante para texto branco nos dois temas (contraste de 5,4:1 ou mais).
enum Brand {
    static let indigo = Color(red: 0x4F / 255, green: 0x46 / 255, blue: 0xE5 / 255)
    static let violet = Color(red: 0x93 / 255, green: 0x33 / 255, blue: 0xEA / 255)

    static let gradient = LinearGradient(
        colors: [indigo, violet],
        startPoint: .leading,
        endPoint: .trailing
    )

    // Cores que mudam com o tema, definidas em código para o app compilar
    // tanto no Xcode quanto no xtool (que não compila catálogos de assets).
    /// Cor de destaque do app (botões, links, controles).
    static let accent = adaptive(light: 0x4F46E5, dark: 0x818CF8)
    /// Estrela de favorito: âmbar escuro no tema claro, amarelo no escuro.
    static let favorite = adaptive(light: 0xA16207, dark: 0xFFD60A)
    /// Fundo atrás dos logos dos canais, mais suave no tema escuro.
    static let logoPlate = adaptive(light: 0xFFFFFF, dark: 0xD4D4DE)

    private static func adaptive(light: UInt32, dark: UInt32) -> Color {
        Color(UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

private extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: 1)
    }
}

// Selo "AO VIVO" com o degradê da marca e um ponto pulsando
struct LiveBadge: View {
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "circle.fill")
                .font(.system(size: 6))
                .symbolEffect(.pulse)
            Text("AO VIVO")
                .font(.caption2.weight(.heavy))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(Brand.gradient, in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Ao vivo")
    }
}

// Barra de progresso do programa com o degradê da marca
struct BrandProgressBar: View {
    let value: Double

    var body: some View {
        Capsule()
            .fill(Color(.systemFill))
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    Capsule()
                        .fill(Brand.gradient)
                        .frame(width: proxy.size.width * min(max(value, 0), 1))
                }
            }
            .frame(height: 4)
            .clipShape(Capsule())
            .accessibilityElement()
            .accessibilityLabel("Progresso do programa")
            .accessibilityValue(Text(value, format: .percent.precision(.fractionLength(0))))
    }
}

// Tema do app: escuro por padrão, combina com TV
enum AppAppearance: String, CaseIterable, Identifiable {
    case dark, light, system

    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .dark: "Escuro"
        case .light: "Claro"
        case .system: "Igual ao iPhone"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .dark: .dark
        case .light: .light
        case .system: nil
        }
    }
}
