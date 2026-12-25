//
//  AppConstants.swift
//  Yala
//
//  App-wide constants (URLs, limits, etc.)
//

import Foundation

enum AppConstants {
    static var termsURL: URL {
        guard let url = URL(string: "https://yala-app.pe/\(localePath)terms") else {
            assertionFailure("Invalid terms URL")
            return URL(string: "https://yala-app.pe/terms")!
        }
        return url
    }

    static var privacyURL: URL {
        guard let url = URL(string: "https://yala-app.pe/\(localePath)privacy") else {
            assertionFailure("Invalid privacy URL")
            return URL(string: "https://yala-app.pe/privacy")!
        }
        return url
    }

    /// El prefijo de idioma de las páginas legales de la web («» en español, «en/» en inglés…).
    private static var localePath: String {
        webLocalePath(forLocalization: Bundle.main.preferredLocalizations.first)
    }

    /// Solo los idiomas con página propia en `yala-app.pe`. Medido con curl el 3-dic-2026: español en la raíz, y
    /// en/de/fr/it/pt, nl/pl/ja/zh-Hans y pt-pt responden 200 (se publicaron el 1-dic; el 30-nov las cuatro primeras
    /// daban 404); `/zh/` sigue en 404, así que el chino va a `zh-Hans/`. Un idioma sin página cae al inglés. Por el
    /// idioma BASE: «es-419» o «pt-BR» caían al `default` y abrían la página en inglés. pt-PT tiene la suya.
    static func webLocalePath(forLocalization localization: String?) -> String {
        guard let localization else { return "" }
        switch LanguageManager.baseLanguageCode(of: localization) {
        case "es": return ""
        case "en": return "en/"
        case "de": return "de/"
        case "fr": return "fr/"
        case "it": return "it/"
        case "pt": return Locale(identifier: localization).region?.identifier == "PT" ? "pt-pt/" : "pt/"
        case "nl": return "nl/"
        case "pl": return "pl/"
        case "ja": return "ja/"
        case "zh": return "zh-Hans/"
        default: return "en/"
        }
    }
    nonisolated static let supportEmail = "admin@yala-app.pe"

    /// Default fallback color hex for categories/budgets (Electric Indigo)
    nonisolated static let defaultColorHex = "#6366F1"
    /// Default subcategory fallback color hex (Neutral Gray)
    static let defaultSubcategoryColorHex = "#9CA3AF"
    /// Default "Others/Remaining" color hex (System Gray)
    static let othersColorHex = "#8E8E93"
    /// El trozo «Sin categoría» de un desglose por categoría (tarta, rankings, Sankey, widget de inicio): gris neutro.
    /// El Informe por categoría no pinta color en esa fila; donde hace falta uno, es este.
    static let uncategorizedColorHex = "#9CA3AF"
    /// Icono del trozo «Sin categoría» donde la fila o la tarta pintan un círculo con icono.
    static let uncategorizedIconName = "questionmark.folder.fill"
}
