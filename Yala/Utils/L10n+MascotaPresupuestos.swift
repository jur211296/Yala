//
//  L10n+MascotaPresupuestos.swift
//  Yala
//
//  Lo que dice Yala IA en presupuestos, estadísticas, hitos y Yala Pro (pieza 7 de la construcción de la mascota, card
//  YAL-453). Tabla propia (`MascotaPresupuestos.strings`), con la misma búsqueda que `MascotaText`, para no tocar
//  `Localizable.strings`.
//
//  Reglas: sin «¡increíble!» ni comparaciones; con «Ocultar montos», ninguna cifra; un presupuesto pasado no se dice con
//  alarma ni con culpa.
//

import Foundation

enum MascotaPresupuestosText {
    static let table = "MascotaPresupuestos"

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        let fullKey = "mascotapresupuestos.\(key)"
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

    /// Todas las claves de la tabla, para la prueba de paridad de los 16 idiomas.
    static let claves = [
        "paraTi.propuesta", "paraTi.propuesta.sinMonto",
        "aviso.pasado", "aviso.pasado.sinMonto", "aviso.cerca", "aviso.cerca.sinMonto",
        "aviso.pregunta.semana", "aviso.pregunta.mes", "aviso.pregunta.anio",
        "aviso.ajustar", "aviso.dejar",
        "hito.mensaje50", "hito.mensaje100",
        "pro.aviso",
    ]

    // MARK: - Punto 11 · «Presupuestos para ti»

    enum ParaTi {
        /// «Te propongo S/ 900.00 al mes para Comidas.»
        static func propuesta(monto: String, nombre: String) -> String { format("paraTi.propuesta", monto, nombre) }
        /// «Tengo una propuesta para Comidas.» Con «Ocultar montos».
        static func propuestaSinMonto(nombre: String) -> String { format("paraTi.propuesta.sinMonto", nombre) }
    }

    // MARK: - Punto 16 · presupuesto cerca y pasado

    enum Aviso {
        /// «Movilidad pasó por S/ 3,030.00.»
        static func pasado(nombre: String, exceso: String) -> String { format("aviso.pasado", nombre, exceso) }
        /// «Movilidad pasó de lo planeado.» Con «Ocultar montos».
        static func pasadoSinMonto(nombre: String) -> String { format("aviso.pasado.sinMonto", nombre) }
        /// «Movilidad va por el 92 % de lo planeado.»
        static func cerca(nombre: String, porcentaje: String) -> String { format("aviso.cerca", nombre, porcentaje) }
        /// «Movilidad está cerca de lo planeado.» Con «Ocultar montos».
        static func cercaSinMonto(nombre: String) -> String { format("aviso.cerca.sinMonto", nombre) }
        /// «¿Lo ajustamos o lo dejas así esta semana / este mes / este año?»
        static func pregunta(_ periodo: BudgetPeriodType) -> String {
            switch periodo {
            case .weekly: return string("aviso.pregunta.semana")
            case .yearly: return string("aviso.pregunta.anio")
            case .monthly, .unique: return string("aviso.pregunta.mes")
            }
        }
        static var ajustar: String { string("aviso.ajustar") }
        static var dejar: String { string("aviso.dejar") }
    }

    // MARK: - Punto 14 · hitos

    enum Hito {
        /// El de 50 sin «¡Impresionante!».
        static var mensaje50: String { string("hito.mensaje50") }
        /// El de 100 sin «Eres un experto en finanzas».
        static var mensaje100: String { string("hito.mensaje100") }
    }

    // MARK: - Punto 17 · la oferta Pro

    enum Pro {
        /// «Te aviso 2 días antes de que termine la prueba.» Solo si el aviso se puede agendar.
        static var aviso: String { string("pro.aviso") }
    }
}
