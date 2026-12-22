//
//  L10n+MascotaVacios.swift
//  Yala
//
//  Lo que dice Yala IA en las pantallas vacías, la carga lenta y Ajustes › Personalización › Yala IA (pieza 6 de la
//  construcción de la mascota, card YAL-452). Tabla propia (`MascotaVacios.strings`), con la misma búsqueda que
//  `MascotaText`, para no tocar `Localizable.strings`. Los errores no tienen texto nuevo: dicen el de hoy.
//

import Foundation

enum MascotaVaciosText {
    static let table = "MascotaVacios"

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        let fullKey = "mascotavacios.\(key)"
        var value = resolution.bundle.localizedString(forKey: fullKey, value: sentinel, table: table)
        if value == sentinel, let parent = resolution.parentBundle {
            value = parent.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        if value == sentinel {
            value = Bundle.main.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        return value == sentinel ? fullKey : value
    }

    /// Las claves de la tabla, para la prueba de los 16 idiomas.
    static let claves = [
        "vacio.saldo", "vacio.registrarGasto", "carga.lenta",
        "ajustes.saludo", "ajustes.mostrar", "ajustes.nombre", "ajustes.dondeAparece",
        "ajustes.vacios", "ajustes.presupuestos", "ajustes.grupos", "ajustes.pie",
        "ajustes.boton", "ajustes.mascota",
    ]

    // MARK: - Punto 15: pantallas vacías

    /// La tarjeta de Saldo sin ningún registro: «Aquí verás cómo va tu saldo cuando registres tu primer gasto.»
    static var vacioSaldo: String { string("vacio.saldo") }
    /// El botón al formulario: «Registrar un gasto».
    static var registrarGasto: String { string("vacio.registrarGasto") }

    // MARK: - Punto 23: carga lenta

    /// Pasados 10 s cargando: «Traigo tus datos de iCloud; puede tardar un poco.»
    static var cargaLenta: String { string("carga.lenta") }

    // MARK: - Punto 25: Ajustes › Personalización › Yala IA

    static var saludo: String { string("ajustes.saludo") }
    static var mostrar: String { string("ajustes.mostrar") }
    static var nombre: String { string("ajustes.nombre") }
    static var dondeAparece: String { string("ajustes.dondeAparece") }
    static var vacios: String { string("ajustes.vacios") }
    static var presupuestos: String { string("ajustes.presupuestos") }
    static var grupos: String { string("ajustes.grupos") }
    static var pie: String { string("ajustes.pie") }

    // MARK: - Personalización, sección «Yala IA» (build 7, card YAL-678)

    /// El interruptor del botón: «Botón de Yala IA».
    static var boton: String { string("ajustes.boton") }
    /// La fila y el título de su pantalla: «Mascota de Yala IA».
    static var mascota: String { string("ajustes.mascota") }
}
