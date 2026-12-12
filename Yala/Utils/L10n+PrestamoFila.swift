//
//  L10n+PrestamoFila.swift
//  Yala
//
//  Los textos nuevos de la fila del préstamo del banco en Planificados (ticket `2026-12-11-prestamo-como-recurrente`,
//  punto 1A). En su propio fichero, como los de cada lote, para no pisar `L10n.swift` con otras sesiones. «Cuota 9 de 24»,
//  «Debes …» y «Terminado» son los de Cuotas 2.4 (`Cuotas24Text`).
//

import Foundation

/// La misma cadena de búsqueda que `ls()` de `L10n.swift` (variante → padre → main → key), que es `private` allí.
private func prestamoFilaString(_ key: String) -> String {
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

enum PrestamoFilaText {
    /// La etiqueta junto al nombre. Solo dentro de Planificados: el tipo se llama «Préstamo del banco», para no chocar
    /// con el «Préstamo» de Compartido.
    static var badge: String { prestamoFilaString("prestamofila.badge") }
}
