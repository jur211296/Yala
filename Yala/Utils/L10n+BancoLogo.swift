//
//  L10n+BancoLogo.swift
//  Yala
//
//  Los textos nuevos del logo del banco de un préstamo (YAL-395, 12-dic-2026). En su propio fichero, como los de cada
//  lote, para no pisar `L10n.swift` con otras sesiones. La foto propia reusa los de «Tu propio logo»
//  (`PagoLogoPropioText`) y los nombres de los países salen del sistema (`Locale.localizedString(forRegionCode:)`).
//

import Foundation

/// La misma cadena de búsqueda que `ls()` de `L10n.swift` (variante → padre → main → key), que es `private` allí.
private func bancoLogoString(_ key: String) -> String {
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

enum BancoLogoText {
    /// Título de la hoja y rótulo de la fila del préstamo en el formulario y en el resumen del asistente.
    static var titulo: String { bancoLogoString("bancologo.titulo") }
    /// El valor de la fila cuando aún no hay banco elegido.
    static var elegir: String { bancoLogoString("bancologo.elegir") }
    /// Cabecera del banco sugerido por el nombre del préstamo o por su cuenta.
    static var sugerido: String { bancoLogoString("bancologo.sugerido") }
    /// Cabecera de lo que encuentra el buscador fuera de los bancos.
    static var otros: String { bancoLogoString("bancologo.otros") }
    /// Pie de la foto propia en el selector del banco.
    static var pieFoto: String { bancoLogoString("bancologo.pieFoto") }
    /// Cabecera de los bancos sin país (no debería salir).
    static var otrosPaises: String { bancoLogoString("bancologo.otrosPaises") }
}
