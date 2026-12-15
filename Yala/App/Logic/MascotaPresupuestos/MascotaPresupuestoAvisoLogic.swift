//
//  MascotaPresupuestoAvisoLogic.swift
//  Yala
//
//  Punto 16 de la mascota Yala IA (pieza 7, card YAL-453): la tarjeta serena arriba de la lista de presupuestos al
//  cruzar el 90 % o el 100 %, una vez por presupuesto, período y nivel. Archivo propio a propósito: no toca la lógica de
//  avisos ni de límites del presupuesto (la cambia otra sesión), solo lee lo que la lista ya calculó.
//
//  Lo visto vive en este dispositivo (`UserDefaults`), como el resto de preferencias de la mascota.
//

import Foundation

enum MascotaPresupuestoAvisoLogic {

    /// Cerca: desde el 90 % de lo planeado. Pasado: por encima del 100 %.
    enum Nivel: String, Equatable, Sendable {
        case cerca, pasado
    }

    /// Lo que la tarjeta necesita de un presupuesto, ya leído (la lógica no toca el `@Model`).
    struct Entrada: Equatable, Sendable {
        var id: UUID
        var nombre: String
        var periodo: BudgetPeriodType
        var activo: Bool
        /// 0–100 (o más), como `BudgetSummary.percentage`.
        var porcentaje: Double
        var gastado: Double
        var limite: Double
        var currencyCode: String
        /// El período que la lista enseña para este presupuesto.
        var intervalo: DateInterval
    }

    struct Aviso: Equatable, Sendable {
        var entrada: Entrada
        var nivel: Nivel
        var clave: String
    }

    static let umbralCerca: Double = 90
    static let umbralPasado: Double = 100
    static let vistosKey = "mascota.presupuestos.avisosVistos"

    /// El nivel de un presupuesto, o `nil` si no toca tarjeta: inactivo, «Único» (no tiene «este mes»), sin límite o
    /// con el período que no está en curso (mirar un mes viejo no avisa).
    static func nivel(_ e: Entrada, now: Date) -> Nivel? {
        guard e.activo, e.periodo != .unique, e.limite > 0, e.intervalo.contains(now) else { return nil }
        if e.porcentaje > umbralPasado { return .pasado }
        if e.porcentaje >= umbralCerca { return .cerca }
        return nil
    }

    /// Presupuesto, inicio del período y nivel: lo que se ve una sola vez.
    static func clave(_ e: Entrada, nivel: Nivel) -> String {
        "\(e.id.uuidString)|\(Int(e.intervalo.start.timeIntervalSince1970))|\(nivel.rawValue)"
    }

    /// La tarjeta que toca, o `nil`. Una sola a la vez: primero los pasados (el que más se pasó), luego los cerca.
    static func siguiente(_ entradas: [Entrada], vistos: Set<String>, now: Date) -> Aviso? {
        let candidatos: [Aviso] = entradas.compactMap { e in
            guard let n = nivel(e, now: now) else { return nil }
            let c = clave(e, nivel: n)
            return vistos.contains(c) ? nil : Aviso(entrada: e, nivel: n, clave: c)
        }
        return candidatos.min { a, b in
            if a.nivel != b.nivel { return a.nivel == .pasado }
            return a.entrada.porcentaje > b.entrada.porcentaje
        }
    }

    // MARK: - Lo visto

    static func vistos(_ defaults: UserDefaults = .standard) -> Set<String> {
        Set(defaults.stringArray(forKey: vistosKey) ?? [])
    }

    static func marcarVisto(_ clave: String, _ defaults: UserDefaults = .standard) {
        var actuales = vistos(defaults)
        guard actuales.insert(clave).inserted else { return }
        // Tope para que la lista no crezca sin fin: lo viejo ya no puede volver a salir (su período pasó).
        defaults.set(Array(actuales.sorted().suffix(200)), forKey: vistosKey)
    }

    // MARK: - El texto

    /// «Movilidad pasó por S/ 3,030.00. ¿Lo ajustamos o lo dejas así este mes?». Con «Ocultar montos», sin cifras (ni
    /// el porcentaje).
    static func frase(_ aviso: Aviso, montosOcultos: Bool, locale: Locale = AppLocale.current,
                      formato: (Double, String) -> String) -> String {
        let e = aviso.entrada
        let primera: String
        switch aviso.nivel {
        case .pasado:
            primera = montosOcultos
                ? MascotaPresupuestosText.Aviso.pasadoSinMonto(nombre: e.nombre)
                : MascotaPresupuestosText.Aviso.pasado(nombre: e.nombre, exceso: formato(max(0, e.gastado - e.limite), e.currencyCode))
        case .cerca:
            let pct = (e.porcentaje / 100).formatted(.percent.precision(.fractionLength(0)).locale(locale))
            primera = montosOcultos
                ? MascotaPresupuestosText.Aviso.cercaSinMonto(nombre: e.nombre)
                : MascotaPresupuestosText.Aviso.cerca(nombre: e.nombre, porcentaje: pct)
        }
        return "\(primera) \(MascotaPresupuestosText.Aviso.pregunta(e.periodo))"
    }
}
