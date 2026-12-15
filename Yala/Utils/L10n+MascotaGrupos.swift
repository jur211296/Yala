//
//  L10n+MascotaGrupos.swift
//  Yala
//
//  Lo que dice Yala IA en Grupos (pieza 3 de la construcción de la mascota, card YAL-449): la presentación de Grupos,
//  el grupo recién creado, la frase del total de Compartido y «Cuentas claras». Tabla propia (`MascotaGrupos.strings`),
//  con la misma búsqueda que `MascotaText`, para no tocar `Localizable.strings`.
//
//  Reglas de Grupos: cuenta sin tomar partido, sin señalar a nadie y con verbos neutros. Lo que te deben nunca pone un
//  importe junto a un nombre; con una sola persona no la nombra.
//

import Foundation

enum MascotaGruposText {
    static let table = "MascotaGrupos"

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        let fullKey = "mascotagrupos.\(key)"
        var value = resolution.bundle.localizedString(forKey: fullKey, value: sentinel, table: table)
        if value == sentinel, let parent = resolution.parentBundle {
            value = parent.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        if value == sentinel {
            value = Bundle.main.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        return value == sentinel ? fullKey : value
    }

    private static func format(_ key: String, _ args: CVarArg...) -> String {
        String(format: string(key), locale: AppLocale.current, arguments: args)
    }

    /// Punto 19 · presentación de Grupos: «Divide gastos con quien quieras. Yo llevo la cuenta.»
    static var empezar: String { string("empezar") }

    /// Punto 20 · grupo creado: «Listo. Te preparo el enlace; quien lo abra entra al grupo.»
    static var invitar: String { string("invitar") }

    // MARK: - Punto 21 · la frase del total de Compartido

    /// «Te deben en Viaje a Cusco.» Una sola persona: no se la nombra.
    static func teDebenUna(grupo: String) -> String { format("tedeben.una", grupo) }
    /// «Ana y Beto te deben en Viaje a Cusco.»
    static func teDebenVarias(nombres: String, grupo: String) -> String { format("tedeben.varias", nombres, grupo) }
    /// «Varias personas te deben en Viaje a Cusco.» Más de tres.
    static func teDebenMuchas(grupo: String) -> String { format("tedeben.muchas", grupo) }
    /// «Tú le debes S/ 40.00 a Ana en Piso compartido.»
    static func debesAUna(monto: String, persona: String, grupo: String) -> String {
        format("debes.una", monto, persona, grupo)
    }
    /// «Tú le debes a Ana en Piso compartido.» Con «Ocultar montos».
    static func debesAUnaSinMonto(persona: String, grupo: String) -> String {
        format("debes.una.sinmonto", persona, grupo)
    }
    /// «Tú debes S/ 60.00 en Piso compartido.» A más de una persona: la suma, sin repartirla por nombre.
    static func debesAVarias(monto: String, grupo: String) -> String { format("debes.varias", monto, grupo) }
    /// «Tú debes en Piso compartido.» Con «Ocultar montos».
    static func debesAVariasSinMonto(grupo: String) -> String { format("debes.varias.sinmonto", grupo) }
    /// «Hay más saldos en tus otros grupos.» Cuando la frase se corta.
    static var masGrupos: String { string("mas") }

    // MARK: - Punto 22 · cuentas claras

    /// «Nadie debe nada en Viaje a Cusco. Si alguien suma un gasto, te aviso.»
    static func cuentasClaras(grupo: String) -> String { format("cuentasclaras", grupo) }
}
