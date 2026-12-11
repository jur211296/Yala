//
//  PresupuestosIACandidatas.swift
//  Yala
//
//  Presupuestos y avisos con IA 2.4, lote 3 (puntos 6 y 7): las propuestas que la IA puede hacer. Las CIFRAS salen de
//  aquí, calculadas con la historia; la IA solo elige cuáles proponer y escribe el porqué (`budgets.suggest`). Así nunca
//  inventa un monto, y sin Pro el mismo cálculo da «Ajusta el límite a lo real» sin llamar al servidor.
//

import Foundation

/// Una propuesta: ajustar el límite de un presupuesto o crear uno nuevo para una subcategoría.
struct CandidataPresupuesto: Equatable, Identifiable, Sendable {
    enum Clase: String, Codable, Sendable { case ajuste, nuevo }

    /// Estable entre llamadas: `a-<id del presupuesto>` o `n-<shortcutID de la subcategoría>`. Es lo que devuelve la IA.
    var id: String
    var clase: Clase
    var nombre: String
    /// El límite que se propone, redondeado (`SugerenciaDeLimite`).
    var monto: Double
    /// Solo en un ajuste: el límite de hoy.
    var limiteActual: Double?
    var currencyCode: String
    /// Lo gastado en cada mes completo, del más viejo al más reciente.
    var totalesPorMes: [Double]
    var budgetID: UUID?
    var subcategoryID: UUID?
    /// Los comercios que más pesan (solo con la cuenta en la nube; en iCloud privado, vacío).
    var comercios: [String] = []
    /// Lo gastado se convirtió en buena parte con una tasa aproximada: la cifra típica que se enseña lleva «≈»
    /// (`ApproximateMarkThreshold`, sobre el número mostrado). La cifra propuesta es un objetivo redondeado y no la lleva.
    var esAproximado: Bool = false
}

/// Por qué «Presupuestos para ti» puede estar vacía.
enum PresupuestosParaTiVacio: Error, Equatable, Sendable {
    /// Menos de un mes completo de registros.
    case pocaHistoria
    /// Hay historia, pero nada que proponer.
    case nadaQueProponer
}

enum PresupuestosIACandidatas {

    /// Un ajuste se propone si lo típico se sale del límite en más de este margen (por arriba o por abajo).
    static let margenAjuste = 0.10
    /// Presupuestos nuevos como mucho.
    static let nuevosMaximos = 3
    /// Un presupuesto nuevo solo para lo que pesa: al menos esta parte del gasto típico del mes.
    static let pesoMinimoNuevo = 0.05

    /// Meses completos de registros de la persona (cualquier movimiento), hasta `HistoriaDelPresupuesto.mesesMaximos`.
    static func mesesCompletos(transacciones: [TransactionItem], now: Date, calendar: Calendar) -> [Date] {
        guard let inicioDeEsteMes = calendar.dateInterval(of: .month, for: now)?.start,
              let primero = transacciones.map(\.date).min(),
              let inicioPrimero = calendar.dateInterval(of: .month, for: primero)?.start else { return [] }
        let primerCompleto = calendar.startOfDay(for: primero) == inicioPrimero
            ? inicioPrimero : (calendar.date(byAdding: .month, value: 1, to: inicioPrimero) ?? inicioPrimero)
        return (1...HistoriaDelPresupuesto.mesesMaximos).reversed().compactMap { atras in
            guard let inicio = calendar.date(byAdding: .month, value: -atras, to: inicioDeEsteMes),
                  inicio >= primerCompleto else { return nil }
            return inicio
        }
    }

    /// El ajuste de UN presupuesto mensual, si toca: lo típico (sin meses aislados) se sale del límite en más del 10 %.
    /// Hacen falta 2 meses completos: con uno, solo presupuestos nuevos.
    static func ajuste(nombre: String, budgetID: UUID, limite: Double, currencyCode: String,
                       meses: [MesDelPresupuesto]) -> CandidataPresupuesto? {
        guard meses.count >= 2, limite > 0, let tipico = SugerenciaDeLimite.tipico(meses), tipico > 0 else { return nil }
        guard abs(tipico - limite) > margenAjuste * limite else { return nil }
        let monto = SugerenciaDeLimite.redondear(tipico)
        guard monto > 0, monto != limite else { return nil }
        return CandidataPresupuesto(
            id: "a-\(budgetID.uuidString)", clase: .ajuste, nombre: nombre, monto: monto, limiteActual: limite,
            currencyCode: currencyCode, totalesPorMes: meses.map(\.total), budgetID: budgetID,
            esAproximado: ApproximateMarkThreshold.marks(
                approximate: meses.map(\.dudoso).reduce(0, +), total: meses.map(\.total).reduce(0, +)))
    }

    /// Una subcategoría de gasto sin presupuesto, con lo gastado en cada mes completo.
    struct GastoSinPresupuesto: Equatable, Sendable {
        var subcategoryID: UUID
        var nombre: String
        var totalesPorMes: [Double]
        var comercios: [String] = []
        /// Σ magnitudes convertidas con tasa aproximada.
        var dudoso: Double = 0
    }

    /// Los presupuestos nuevos: las subcategorías sin presupuesto que se repiten (todos los meses con uno o dos de
    /// historia; al menos 2 con más) y pesan al menos el 5 % del gasto típico. Las 3 que más pesan.
    static func nuevos(_ gastos: [GastoSinPresupuesto], gastoTipicoDelMes: Double, currencyCode: String)
        -> [CandidataPresupuesto]
    {
        gastos.compactMap { g -> (CandidataPresupuesto, Double)? in
            let meses = g.totalesPorMes.count
            guard meses >= 1 else { return nil }
            let conGasto = g.totalesPorMes.filter { $0 > 0 }.count
            guard conGasto >= min(meses, 2) else { return nil }
            let tipico = g.totalesPorMes.reduce(0, +) / Double(meses)
            guard tipico > 0, gastoTipicoDelMes <= 0 || tipico >= pesoMinimoNuevo * gastoTipicoDelMes else { return nil }
            let candidata = CandidataPresupuesto(
                id: "n-\(g.subcategoryID.uuidString)", clase: .nuevo, nombre: g.nombre,
                monto: SugerenciaDeLimite.redondear(tipico), limiteActual: nil, currencyCode: currencyCode,
                totalesPorMes: g.totalesPorMes, subcategoryID: g.subcategoryID, comercios: g.comercios,
                esAproximado: ApproximateMarkThreshold.marks(approximate: g.dudoso, total: g.totalesPorMes.reduce(0, +)))
            return (candidata, tipico)
        }
        .sorted { $0.1 > $1.1 }
        .prefix(nuevosMaximos)
        .map(\.0)
    }

    /// Lo que ve «Presupuestos para ti»: sin un mes completo, vacío explicado; con uno, solo nuevos.
    static func lista(mesesCompletos: Int, ajustes: [CandidataPresupuesto], nuevos: [CandidataPresupuesto])
        -> Result<[CandidataPresupuesto], PresupuestosParaTiVacio>
    {
        guard mesesCompletos >= 1 else { return .failure(.pocaHistoria) }
        let todas = (mesesCompletos >= 2 ? ajustes : []) + nuevos
        return todas.isEmpty ? .failure(.nadaQueProponer) : .success(todas)
    }

    /// El botón: cuántos se crean y cuántos se ajustan con lo marcado («Crear 2 y ajustar 1»).
    static func cuenta(_ marcadas: [CandidataPresupuesto]) -> (crear: Int, ajustar: Int) {
        (marcadas.filter { $0.clase == .nuevo }.count, marcadas.filter { $0.clase == .ajuste }.count)
    }
}

// MARK: - La petición y la respuesta de la IA

/// Lo que viaja a `budgets.suggest`. En iCloud privado, lo mínimo (categorías, límites y totales por mes: lo que dice el
/// permiso de Estadísticas); con la cuenta en la nube, además los comercios que más pesan, para que el porqué sea preciso.
struct PresupuestosIAPeticion: Encodable, Equatable {
    struct Candidata: Encodable, Equatable {
        var id: String
        var kind: String
        var name: String
        var amount: Int
        var currentLimit: Int?
        var monthlyTotals: [Int]
        var merchants: [String]?
    }
    var language: String
    var currency: String
    var candidates: [Candidata]

    static func armar(_ candidatas: [CandidataPresupuesto], enLaNube: Bool, idioma: String) -> PresupuestosIAPeticion {
        PresupuestosIAPeticion(
            language: idioma,
            currency: candidatas.first?.currencyCode ?? "",
            candidates: candidatas.map { c in
                Candidata(
                    id: c.id, kind: c.clase.rawValue, name: c.nombre, amount: Int(c.monto.rounded()),
                    currentLimit: c.limiteActual.map { Int($0.rounded()) },
                    monthlyTotals: c.totalesPorMes.map { Int($0.rounded()) },
                    merchants: enLaNube && !c.comercios.isEmpty ? Array(c.comercios.prefix(3)) : nil)
            })
    }
}

/// La respuesta de `budgets.suggest` (`BUDGETS_SUGGEST_SCHEMA` del gateway).
struct PresupuestosIARespuesta: Decodable, Equatable {
    struct Sugerencia: Decodable, Equatable {
        var id: String
        var reason: String
    }
    var suggestions: [Sugerencia]
    var advice: String?
}

/// Una propuesta de la IA lista para enseñar: la cifra es la calculada; la IA pone el porqué.
struct SugerenciaIA: Equatable, Identifiable, Sendable {
    var candidata: CandidataPresupuesto
    var porque: String
    var id: String { candidata.id }
}

enum PresupuestosIARespuestaLogica {
    /// Junta la respuesta con las candidatas: descarta todo id que no se mandó, repetidos y porqués vacíos. Nunca usa una
    /// cifra de la IA (no la trae).
    static func sugerencias(_ respuesta: PresupuestosIARespuesta, candidatas: [CandidataPresupuesto]) -> [SugerenciaIA] {
        let porID = Dictionary(candidatas.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        var vistas = Set<String>()
        return respuesta.suggestions.compactMap { s in
            let porque = s.reason.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let c = porID[s.id], !porque.isEmpty, vistas.insert(s.id).inserted else { return nil }
            return SugerenciaIA(candidata: c, porque: porque)
        }
    }
}
