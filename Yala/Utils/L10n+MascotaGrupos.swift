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

    /// «En Piso, le debes S/ 40.00 a Ana.» El grupo una vez y lo que pasa en él.
    static func linea(grupo: String, que: String) -> String { format("linea", grupo, que) }

    /// «Beto te debe S/ 20.00, y tú le debes S/ 40.00 a Ana»: en el mismo grupo, personas distintas.
    static func dos(teDeben: String, debes: String) -> String { format("dos", teDeben, debes) }

    /// «Ana te debe S/ 40.00», «Beto y Ana te deben S/ 190.00 en total». Con «Ocultar montos» (`monto` nil), «te debe dinero».
    static func teDeben(_ quienes: MascotaGruposFrase.Quienes, monto: String?) -> String {
        switch (quienes, monto) {
        case (.una(let persona), let monto?): format("tedebe.una", persona, monto)
        case (.una(let persona), nil): format("tedebe.una.sinmonto", persona)
        case (.varias(let nombres), let monto?): format("tedeben.varias", nombres, monto)
        case (.varias(let nombres), nil): format("tedeben.varias.sinmonto", nombres)
        case (.muchas, let monto?): format("tedeben.muchas", monto)
        case (.muchas, nil): string("tedeben.muchas.sinmonto")
        }
    }

    /// «le debes S/ 40.00 a Ana», «les debes S/ 60.00 en total a Ana y Beto». Con «Ocultar montos», «le debes dinero a Ana».
    static func debes(_ quienes: MascotaGruposFrase.Quienes, monto: String?) -> String {
        switch (quienes, monto) {
        case (.una(let persona), let monto?): format("debes.una", monto, persona)
        case (.una(let persona), nil): format("debes.una.sinmonto", persona)
        case (.varias(let nombres), let monto?): format("debes.varias", monto, nombres)
        case (.varias(let nombres), nil): format("debes.varias.sinmonto", nombres)
        case (.muchas, let monto?): format("debes.muchas", monto)
        case (.muchas, nil): string("debes.muchas.sinmonto")
        }
    }

    /// «Ana te debe US$ 40.00 y tú le debes S/ 60.00»: la misma persona en los dos sentidos.
    static func mutuo(persona: String, teDebe: String?, leDebes: String?) -> String {
        guard let teDebe, let leDebes else { return format("mutuo.sinmonto", persona) }
        return format("mutuo", persona, teDebe, leDebes)
    }

    /// «También tienes cuentas pendientes en otro grupo / en otros grupos.» Cuando la frase se corta.
    static func masGrupos(quedan: Int) -> String { string(quedan == 1 ? "mas.uno" : "mas.varios") }

    // MARK: - Punto 22 · cuentas claras

    /// «Nadie debe nada en Viaje a Cusco. Si alguien suma un gasto, te aviso.»
    static func cuentasClaras(grupo: String) -> String { format("cuentasclaras", grupo) }
}
