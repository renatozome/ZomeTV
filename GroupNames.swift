import Foundation

enum GroupNames {
    static let pt: [String: String] = [
        "Animation": "Animação", "Auto": "Automotivo", "Business": "Negócios",
        "Classic": "Clássicos", "Comedy": "Comédia", "Cooking": "Culinária",
        "Culture": "Cultura", "Documentary": "Documentários", "Education": "Educação",
        "Entertainment": "Entretenimento", "Family": "Família", "General": "Geral",
        "Kids": "Infantil", "Legislative": "Legislativo", "Lifestyle": "Estilo de vida",
        "Movies": "Filmes", "Music": "Música", "News": "Notícias",
        "Outdoor": "Ao ar livre", "Relax": "Relax", "Religious": "Religioso",
        "Science": "Ciência", "Series": "Séries", "Shop": "Compras",
        "Sports": "Esportes", "Travel": "Viagens", "Weather": "Clima",
        "Undefined": "Outros", "Sem grupo": "Sem grupo"
    ]

    static func label(_ name: String) -> String { pt[name] ?? name }
}

extension Channel {
    // "Animation;Comedy;Kids" vira ["Animation", "Comedy", "Kids"]
    var categories: [String] {
        group.split(separator: ";").map { $0.trimmingCharacters(in: .whitespaces) }
    }

    // Texto para mostrar na lista: "Animação · Comédia · Infantil"
    var groupLabel: String {
        categories.map { GroupNames.label($0) }.joined(separator: " · ")
    }
}
