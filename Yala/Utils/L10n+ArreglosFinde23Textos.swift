//
//  L10n+ArreglosFinde23Textos.swift
//  Yala
//
//  Textos del lote «Arreglos 2.3 (3 de 3)»: idioma, bienvenida y tutoriales. En su propio fichero, como los de cada lote,
//  para no pisar `L10n.swift` con otras sesiones.
//

import Foundation

/// La misma cadena de búsqueda que `ls()` de `L10n.swift` (variante → padre → main → key), que es `private` allí.
private func af23(_ key: String) -> String {
    let resolution = LanguageManager.resolved
    let sentinel = "__YALA_MISSING__"
    let variantValue = NSLocalizedString(key, bundle: resolution.bundle, value: sentinel, comment: "")
    if variantValue != sentinel { return variantValue }
    if let parent = resolution.parentBundle {
        let parentValue = NSLocalizedString(key, bundle: parent, value: sentinel, comment: "")
        if parentValue != sentinel { return parentValue }
    }
    let mainValue = NSLocalizedString(key, bundle: .main, value: sentinel, comment: "")
    if mainValue != sentinel { return mainValue }
    return key
}

extension L10n {
    enum ArreglosFinde23 {
        /// La fila «Siri y Atajos» de Ajustes, en el idioma de Yala. Con `String(localized:)` seguía el del teléfono.
        static var siriShortcutsRow: String { af23("settings.siriShortcuts") }

        /// «Tú decides» de «Antes de empezar» cuando la pantalla da también el permiso de la nube (opción A de Jürgen,
        /// 28-nov-2026): dónde se apaga todo y qué fila apaga solo la parte de la cuenta de Yala.
        static func aiConsentDecideCloudBody(path: String, row: String) -> String {
            String(format: af23("arreglosFinde23.aiConsent.decideCloudBody"), locale: LanguageManager.resolved.locale,
                   path, row)
        }
    }
}
