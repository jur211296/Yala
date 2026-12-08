//
//  IntegracionGuiaEscucha.swift
//  Yala
//
//  El último paso de cada guía espera el primer gasto de esa fuente y lo celebra con el gasto ya en la Bandeja (criterio 8
//  del ticket). Yala no ve la automatización ni el filtro de Gmail: lo único que prueba que el paso quedó hecho es que
//  llegue algo. Aquí la regla de qué cuenta como «llegó», pura y con tests.
//

import Foundation

/// Lo que la escucha mira de un borrador de la Bandeja.
struct IntegracionGuiaLlegada: Equatable, Sendable {
    let fuente: DraftSourceType
    let creadoEn: Date
    /// La evidencia del borrador: en Avisos, la marca de la app que avisó («Yape»).
    let evidencia: String?
}

enum IntegracionGuiaEscucha {
    /// Un margen hacia atrás: el borrador puede nacer un instante antes de que la pantalla anote que empezó a escuchar
    /// (la app vuelve de Atajos, drena la cola y luego pinta el paso).
    static let margen: TimeInterval = 120

    /// ¿Esta llegada es el primer gasto que espera la guía? De su fuente y de después de empezar a escuchar. En Avisos,
    /// además, de la app elegida: un aviso de otra app que ya estaba conectada no prueba esta automatización. Con «Otra
    /// app» vale cualquiera, porque el aviso de una app sin reglas no trae la marca.
    static func cuenta(
        _ llegada: IntegracionGuiaLlegada, guia: IntegracionGuiaID, desde: Date, app: BankNoticeBank
    ) -> Bool {
        guard llegada.fuente == guia.fuente, llegada.creadoEn >= desde.addingTimeInterval(-margen) else { return false }
        guard guia == .avisos, app != .other else { return true }
        return llegada.evidencia == app.brandName
    }

    /// La primera llegada que cuenta, la más antigua.
    static func primera(
        _ llegadas: [IntegracionGuiaLlegada], guia: IntegracionGuiaID, desde: Date, app: BankNoticeBank
    ) -> IntegracionGuiaLlegada? {
        llegadas.filter { cuenta($0, guia: guia, desde: desde, app: app) }.min { $0.creadoEn < $1.creadoEn }
    }
}
