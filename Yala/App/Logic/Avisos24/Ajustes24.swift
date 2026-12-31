//
//  Ajustes24.swift
//  Yala
//
//  Los ajustes de avisos de 2.4: interruptor general, horas de silencio y los interruptores que no tenían dueño. Viven en
//  el App Group (no en el modelo sincronizado: `NotificationItem` no gana campos, que serían esquema de CloudKit), porque
//  la extensión de notificaciones también tiene que leer el silencio. Los interruptores que ya tenían dueño (pagos,
//  grupos, deudas, presupuesto, «si hoy no anotaste nada») siguen en el suyo y aquí solo se copian para decidir.
//  Desde YAL-884 viajan con las preferencias de la cuenta (`AvisosEnLaCuenta`).
//

import Foundation

/// El horario de silencio: de `desde` a `hasta`, en minutos desde medianoche. Cruza la medianoche si `desde > hasta`.
nonisolated struct Silencio24: Equatable, Sendable, Codable {
    var encendido: Bool
    /// Minuto del día en que empieza (22:00 = 1320).
    var desde: Int
    /// Minuto del día en que termina (7:00 = 420). Ese minuto ya no es silencio.
    var hasta: Int

    static let deFabrica = Silencio24(encendido: true, desde: 22 * 60, hasta: 7 * 60)

    /// ¿Esta hora cae dentro del silencio? Bordes: 21:59 no, 22:00 sí, 6:59 sí, 7:00 no.
    func contiene(_ fecha: Date, calendar: Calendar = .current) -> Bool {
        guard desde != hasta else { return false }
        let c = calendar.dateComponents([.hour, .minute], from: fecha)
        let minuto = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        if desde < hasta { return minuto >= desde && minuto < hasta }
        return minuto >= desde || minuto < hasta
    }

    /// El primer instante después de `fecha` en que el silencio termina (las 7:00 de hoy o de mañana).
    func fin(despuesDe fecha: Date, calendar: Calendar = .current) -> Date {
        let inicioDelDia = calendar.startOfDay(for: fecha)
        guard let hoy = calendar.date(byAdding: .minute, value: hasta, to: inicioDelDia) else { return fecha }
        if hoy > fecha { return hoy }
        return calendar.date(byAdding: .day, value: 1, to: hoy) ?? hoy
    }

    /// «22:00» con el formato de hora del idioma.
    static func texto(minuto: Int, calendar: Calendar = .current, locale: Locale = .current) -> String {
        var c = DateComponents()
        c.hour = minuto / 60
        c.minute = minuto % 60
        let fecha = calendar.date(from: c) ?? Date(timeIntervalSinceReferenceDate: 0)
        return fecha.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(locale))
    }
}

/// Lo que decide si un aviso sale. Puro: lo arma `Ajustes24Almacen` con lo guardado y los dueños de cada interruptor.
nonisolated struct Ajustes24: Equatable, Sendable {
    var general: Bool = true
    var silencio: Silencio24 = .deFabrica
    var interruptores: [Interruptor24: Bool] = [:]

    func estaEncendido(_ interruptor: Interruptor24) -> Bool { interruptores[interruptor] ?? true }

    static let deFabrica = Ajustes24()
}

/// Dónde se guardan. `UserDefaults` del App Group (la extensión lo lee con las mismas claves).
nonisolated enum Ajustes24Almacen {

    static let claveGeneral = "avisos24.general"
    static let claveSilencioEncendido = "avisos24.silencio.encendido"
    static let claveSilencioDesde = "avisos24.silencio.desde"
    static let claveSilencioHasta = "avisos24.silencio.hasta"
    static let claveGastosPorRevisar = "avisos24.gastosPorRevisar"
    static let claveTarjeta = "avisos24.tarjeta"
    static let clavePrestamos = "avisos24.prestamos"
    /// La migración de 2.4 ya corrió en este teléfono.
    static let claveMigrado = "avisos24.migrado"

    static var defaults: UserDefaults {
        UserDefaults(suiteName: WidgetURLHelper.appGroupIdentifier) ?? .standard
    }

    private static func bool(_ clave: String, en d: UserDefaults, porDefecto: Bool) -> Bool {
        d.object(forKey: clave) == nil ? porDefecto : d.bool(forKey: clave)
    }

    /// Lo guardado aquí; los interruptores con otro dueño quedan encendidos (su dueño ya filtra antes de mandar).
    static func leer(_ d: UserDefaults = defaults) -> Ajustes24 {
        var a = Ajustes24()
        a.general = bool(claveGeneral, en: d, porDefecto: true)
        a.silencio = Silencio24(
            encendido: bool(claveSilencioEncendido, en: d, porDefecto: true),
            desde: d.object(forKey: claveSilencioDesde) == nil ? Silencio24.deFabrica.desde : d.integer(forKey: claveSilencioDesde),
            hasta: d.object(forKey: claveSilencioHasta) == nil ? Silencio24.deFabrica.hasta : d.integer(forKey: claveSilencioHasta))
        a.interruptores[.gastosPorRevisar] = bool(claveGastosPorRevisar, en: d, porDefecto: true)
        a.interruptores[.tarjeta] = bool(claveTarjeta, en: d, porDefecto: true)
        a.interruptores[.prestamos] = bool(clavePrestamos, en: d, porDefecto: true)
        return a
    }

    static func guardarGeneral(_ valor: Bool, _ d: UserDefaults = defaults) { d.set(valor, forKey: claveGeneral) }

    static func guardarSilencio(_ s: Silencio24, _ d: UserDefaults = defaults) {
        d.set(s.encendido, forKey: claveSilencioEncendido)
        d.set(s.desde, forKey: claveSilencioDesde)
        d.set(s.hasta, forKey: claveSilencioHasta)
    }

    static func guardar(_ interruptor: Interruptor24, _ valor: Bool, _ d: UserDefaults = defaults) {
        switch interruptor {
        case .gastosPorRevisar: d.set(valor, forKey: claveGastosPorRevisar)
        case .tarjeta: d.set(valor, forKey: claveTarjeta)
        case .prestamos: d.set(valor, forKey: clavePrestamos)
        default: break
        }
    }
}

/// Qué cambia al actualizar a 2.4. Nada de lo que la persona encendió se apaga: los informes y recordatorios siguen
/// llegando (sin sonar), y «Resumen del día» con ellos. Solo una instalación nueva nace con grupos y deudas encendidos.
nonisolated enum Migracion24 {

    /// Lo que hay que escribir en los dueños de siempre la primera vez que corre 2.4.
    nonisolated struct Plan: Equatable, Sendable {
        var encenderGrupos: Bool
        var encenderDeudas: Bool
    }

    /// - Parameters:
    ///   - yaMigrado: la marca de este teléfono.
    ///   - esInstalacionNueva: sin avisos sembrados antes de 2.4 (ningún `NotificationItem` tocado por la persona).
    static func plan(yaMigrado: Bool, esInstalacionNueva: Bool) -> Plan? {
        guard !yaMigrado else { return nil }
        guard esInstalacionNueva else { return Plan(encenderGrupos: false, encenderDeudas: false) }
        return Plan(encenderGrupos: true, encenderDeudas: true)
    }
}
