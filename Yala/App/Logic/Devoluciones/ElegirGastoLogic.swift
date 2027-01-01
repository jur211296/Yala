//
//  ElegirGastoLogic.swift
//  Yala
//
//  El buscador «Elige el gasto» (devoluciones, propuesta E, pieza 4): qué gastos se ofrecen, cómo se buscan, cuáles se
//  sugieren y cómo se agrupan por mes y día. Trabaja sobre copias sueltas (`Candidato`), sin SwiftData, para buscar en
//  todo el historial fuera del hilo principal. No guarda nada.
//
//  La regla de texto y monto es la de Buscar (`RecordsListSearchLogic`), aplicada palabra por palabra: «delivery visa»
//  encuentra el delivery que se pagó con la Visa.
//

import Foundation
import SwiftData

nonisolated enum ElegirGastoLogic {

    // MARK: - Qué se ofrece

    /// Lo que decide si un registro puede recibir una devolución.
    struct Rasgos: Equatable {
        var importe: Double
        var esIngreso: Bool
        var tipoDeAjuste: String?
        var parDeTransferencia: String?
        var gastoDeGrupo: String?
        var zonaDeGrupo: String?
        var pagoDeGrupo: String?
        var esCuentaDeSistema = false
    }

    /// Solo gastos corrientes. Fuera: ingresos, devoluciones (positivas), transferencias, ajustes de saldo y todo lo de
    /// grupo, que incluye los préstamos con una persona (son pagos de grupo).
    static func seOfrece(_ r: Rasgos) -> Bool {
        r.importe.isFinite && r.importe < 0 && !r.esIngreso
            && r.tipoDeAjuste == nil && r.parDeTransferencia == nil
            && r.gastoDeGrupo == nil && r.zonaDeGrupo == nil && r.pagoDeGrupo == nil
            && !r.esCuentaDeSistema
    }

    // MARK: - La copia que se busca

    struct Candidato: Identifiable, Equatable, Sendable {
        let id: PersistentIdentifier
        let fecha: Date
        let creado: Date
        /// En positivo, en la moneda del registro.
        let importe: Double
        let divisa: String
        /// En positivo, en la moneda principal; `nil` si falta y el gasto no es reciente.
        let importeEnPreferida: Double?
        var nota: String?
        var categoria: String?
        var subcategoria: String?
        var cuenta: String?
        var necesidad: String?
        var etiquetas: [String] = []
    }

    // MARK: - Lo que se pide

    /// El lugar de los filtros (período, cuenta, categoría, necesidad y monto), que llegan en la pieza 5: aquí van sus
    /// campos, `activos` los cuenta y `admite` los aplica. La pantalla ya los lee para buscar, sugerir y limpiar.
    struct Filtros: Equatable, Sendable {
        var activos: Int { 0 }
        func admite(_ gasto: Candidato) -> Bool { true }
    }

    struct Criterio: Equatable, Sendable {
        var texto = ""
        var filtros = Filtros()

        var textoLimpio: String { texto.trimmingCharacters(in: .whitespacesAndNewlines) }
        /// Sin texto ni filtros: se ven las sugerencias y todo el historial.
        var estaVacio: Bool { textoLimpio.isEmpty && filtros.activos == 0 }
    }

    /// El ingreso para el que se busca: su monto decide las sugerencias.
    struct Referencia: Equatable, Sendable {
        let importe: Double
        let divisa: String
        var importeEnPreferida: Double?
    }

    // MARK: - Buscar

    /// Los gastos que cumplen, del más reciente al más antiguo.
    static func buscar(_ gastos: [Candidato], _ criterio: Criterio) -> [Candidato] {
        let texto = criterio.textoLimpio
        let entero = RecordsListSearchLogic.query(texto)
        let partes = palabras(texto).map(RecordsListSearchLogic.query)
        return gastos.filter { gasto in
            guard criterio.filtros.admite(gasto) else { return false }
            guard !texto.isEmpty else { return true }
            let campos = campos(gasto)
            if RecordsListSearchLogic.matches(campos, query: entero) { return true }
            return partes.count > 1 && partes.allSatisfy { RecordsListSearchLogic.matches(campos, query: $0) }
        }
        .sorted(by: masRecientePrimero)
    }

    /// Las palabras que se exigen. Un símbolo de moneda suelto («S/» en «delivery S/ 100») no es una palabra.
    static func palabras(_ texto: String) -> [String] {
        let monedas: Set<Character> = ["$", "/", "€", "£", "¥", "₩", "₹", "₱"]
        return texto.split(whereSeparator: \.isWhitespace).map(String.init).filter { palabra in
            palabra.contains(where: \.isNumber) || palabra.count > 3 || !palabra.contains(where: monedas.contains)
        }
    }

    private static func campos(_ gasto: Candidato) -> RecordsListSearchLogic.Fields {
        RecordsListSearchLogic.Fields(
            note: gasto.nota, category: gasto.categoria, subcategory: gasto.subcategoria, account: gasto.cuenta,
            need: gasto.necesidad, tags: gasto.etiquetas, signedAmount: gasto.importe)
    }

    private static func masRecientePrimero(_ a: Candidato, _ b: Candidato) -> Bool {
        a.fecha != b.fecha ? a.fecha > b.fecha : a.creado > b.creado
    }

    // MARK: - Sugerir

    static let maximoDeSugerencias = 3
    static let diasRecientes = 30

    /// Hasta 3 gastos de los últimos 30 días de ese monto o más, del más reciente al más antiguo. Son una ayuda: ninguno
    /// queda elegido. Sin monto no hay sugerencias.
    static func sugerencias(
        _ gastos: [Candidato], para referencia: Referencia?, ahora: Date = .now, calendar: Calendar = .current
    ) -> [Candidato] {
        guard let referencia, referencia.importe.isFinite, referencia.importe > 0 else { return [] }
        let hoy = calendar.startOfDay(for: ahora)
        guard let desde = calendar.date(byAdding: .day, value: -(diasRecientes - 1), to: hoy),
              let manana = calendar.date(byAdding: .day, value: 1, to: hoy) else { return [] }
        let recientes = gastos.filter { $0.fecha >= desde && $0.fecha < manana && alcanza($0, referencia) }
        return Array(recientes.sorted(by: masRecientePrimero).prefix(maximoDeSugerencias))
    }

    /// En la misma moneda, importe contra importe; en otra, los dos en la moneda principal. Medio céntimo de holgura.
    private static func alcanza(_ gasto: Candidato, _ referencia: Referencia) -> Bool {
        let holgura = 0.005
        if gasto.divisa == referencia.divisa { return gasto.importe >= referencia.importe - holgura }
        guard let gastado = gasto.importeEnPreferida, let pedido = referencia.importeEnPreferida else { return false }
        return gastado >= pedido - holgura
    }

    // MARK: - Por mes y día, por tramos

    struct Dia: Identifiable, Equatable, Sendable {
        let fecha: Date
        let gastos: [Candidato]
        var id: Date { fecha }
    }

    struct Mes: Identifiable, Equatable, Sendable {
        let inicio: Date
        /// Los gastos del mes en todo el resultado, aunque todavía no se haya bajado hasta ellos.
        let total: Int
        let dias: [Dia]
        var id: Date { inicio }
    }

    /// Cuántos gastos más se pintan cada vez que se llega al final.
    static let tramo = 60

    /// Los primeros `limite` gastos, por mes y día. `gastos` llega ya ordenado.
    static func meses(_ gastos: [Candidato], limite: Int, calendar: Calendar = .current) -> [Mes] {
        func mes(_ fecha: Date) -> Date {
            calendar.dateInterval(of: .month, for: fecha)?.start ?? calendar.startOfDay(for: fecha)
        }
        var totales: [Date: Int] = [:]
        for gasto in gastos { totales[mes(gasto.fecha), default: 0] += 1 }
        let porDia = Dictionary(grouping: gastos.prefix(limite)) { calendar.startOfDay(for: $0.fecha) }
        let porMes = Dictionary(grouping: porDia.map { Dia(fecha: $0.key, gastos: $0.value) }) { mes($0.fecha) }
        return porMes
            .map { Mes(inicio: $0.key, total: totales[$0.key] ?? 0, dias: $0.value.sorted { $0.fecha > $1.fecha }) }
            .sorted { $0.inicio > $1.inicio }
    }

    // MARK: - Todo junto

    struct Resultado: Equatable, Sendable {
        /// El criterio con el que se calculó: la pantalla pinta los títulos de este, no del que se está escribiendo.
        let criterio: Criterio
        let gastos: [Candidato]
        let sugerencias: [Candidato]
    }

    static func resultado(
        _ gastos: [Candidato], criterio: Criterio, referencia: Referencia?, ahora: Date = .now,
        calendar: Calendar = .current
    ) -> Resultado {
        Resultado(
            criterio: criterio,
            gastos: buscar(gastos, criterio),
            sugerencias: criterio.estaVacio
                ? sugerencias(gastos, para: referencia, ahora: ahora, calendar: calendar) : [])
    }
}

// MARK: - Desde SwiftData

extension ElegirGastoLogic {

    /// Los gastos que se ofrecen, del más reciente al más antiguo. Un fallo al leer se lanza: no es «no hay gastos».
    @MainActor
    static func leer(_ context: ModelContext) throws -> [TransactionItem] {
        let descriptor = FetchDescriptor<TransactionItem>(
            predicate: #Predicate { $0.amount < 0 && $0.balanceAdjustmentType == nil && $0.transferPairID == nil },
            sortBy: [SortDescriptor(\.date, order: .reverse), SortDescriptor(\.createdAt, order: .reverse)])
        let gastos = RecordPendingDeletion.shared.visible(try context.fetch(descriptor)).filter { seOfrece(rasgos($0)) }
        // Un préstamo aprobado en la Bandeja no lleva marca de grupo en el registro: se reconoce por su pago. Es la misma
        // regla con la que `DevolucionesService` rechaza la unión.
        let dePrestamo = PrestamosEnEstadisticas.filas(de: gastos, context: context)
        return dePrestamo.isEmpty ? gastos : gastos.filter { !dePrestamo.contains($0.persistentModelID) }
    }

    @MainActor
    static func rasgos(_ tx: TransactionItem) -> Rasgos {
        Rasgos(
            importe: tx.amount, esIngreso: TransactionClassificationLogic.isIncome(tx),
            tipoDeAjuste: tx.balanceAdjustmentType, parDeTransferencia: tx.transferPairID,
            gastoDeGrupo: tx.splitExpenseID, zonaDeGrupo: tx.splitGroupZoneID, pagoDeGrupo: tx.splitSettlementID,
            esCuentaDeSistema: tx.account?.isSystemAccount == true)
    }

    @MainActor
    static func candidato(
        _ tx: TransactionItem, preferida: String, etiquetas: [String], converter: CurrencyConverting,
        ahora: Date = .now
    ) -> Candidato {
        let sinNecesidad = tx.subcategory == nil && tx.needOverride == nil
        return Candidato(
            id: tx.persistentModelID, fecha: tx.date, creado: tx.createdAt, importe: abs(tx.amount),
            divisa: tx.currencyCode,
            importeEnPreferida: enPreferida(tx, preferida: preferida, converter: converter, ahora: ahora),
            nota: tx.note, categoria: tx.category?.name, subcategoria: tx.subcategory?.name, cuenta: tx.account?.name,
            necesidad: sinNecesidad ? nil : tx.effectiveNeed.displayName, etiquetas: etiquetas)
    }

    /// El importe en la moneda principal. Si el guardado falta o es de otra moneda principal, se reconvierte, pero solo
    /// en lo reciente: las sugerencias son las únicas que lo leen, y así no se consultan tasas de todo el historial.
    @MainActor
    private static func enPreferida(
        _ tx: TransactionItem, preferida: String, converter: CurrencyConverting, ahora: Date
    ) -> Double? {
        let seLee = CashFlowCalculator.readsStoredAmount(tx, currencyCode: preferida, adjustment: .none)
        let margen = TimeInterval((diasRecientes + 1) * 86_400)
        guard seLee || tx.date >= ahora.addingTimeInterval(-margen) else { return nil }
        return abs(CashFlowCalculator.resolvedAmount(
            tx, currencyCode: preferida, adjustment: .none, converter: converter).value)
    }
}
