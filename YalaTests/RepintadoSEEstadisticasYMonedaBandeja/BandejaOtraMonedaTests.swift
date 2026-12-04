//
//  BandejaOtraMonedaTests.swift
//  YalaTests
//
//  Repintado SE, Estadísticas y moneda en la Bandeja (29-nov-2026), punto 4. Un cargo en otra moneda (correo del banco,
//  Apple Pay, aviso) no se unía ni se preguntaba: ningún llamador del emparejador le pasaba tasas. Ahora se convierte con
//  la tasa del día del cargo y, por la opción A de Jürgen (29-nov): se une solo con la tasa EXACTA de ese día y ±1 % (y
//  cuenta, hora y comercio casando); hasta ±4 %, o con una tasa aproximada, se pregunta «¿Es el mismo gasto?».
//
//  Escenario: un café de 10 dólares por Apple Pay contra el correo del banco en soles, a 3,80 el dólar ese día.
//

import Foundation
import Testing

@testable import Yala

@Suite("Bandeja · cargo en otra moneda")
struct BandejaOtraMonedaTests {

    private typealias F = MatchFixtures

    /// El día 15 el dólar vale 3,80 (tasa exacta); cualquier otro día solo hay la del 15 arrastrada (aproximada).
    private static let rates: InboxMatchLogic.RateConverter = { amount, from, to, date in
        let exact = F.lima.isDate(date, inSameDayAs: F.at(day: 15, 12))
        switch (from, to) {
        case ("USD", "PEN"): return .init(amount: amount * 3.80, isExactRate: exact)
        case ("PEN", "USD"): return .init(amount: amount / 3.80, isExactRate: exact)
        default: return nil
        }
    }

    /// Lo mismo, pero la tasa del día no llegó: la conversión sale de la tabla fija.
    private static let approximateRates: InboxMatchLogic.RateConverter = { amount, from, to, _ in
        from == "USD" && to == "PEN" ? .init(amount: amount * 3.80, isExactRate: false) : nil
    }

    private func dollars(_ amount: Double = -10) -> InboxMatchLogic.Candidate {
        F.applePay(amount, currency: "USD", 9, 0)
    }

    private func decide(
        _ arriving: InboxMatchLogic.Candidate, pending: InboxMatchLogic.Candidate,
        rates: InboxMatchLogic.RateConverter? = BandejaOtraMonedaTests.rates
    ) -> (InboxMatchLogic.Decision, UUID) {
        let consumption = InboxMatchLogic.Consumption(pending)
        return (InboxMatchLogic.decide(arriving, pending: [consumption], rates: rates, calendar: F.lima), consumption.id)
    }

    // MARK: - Casa, duda y no casa

    @Test("Casa: USD contra PEN con la tasa exacta de ese día y la misma cifra se une solo")
    func casa_seUneSolo() {
        let (decision, id) = decide(dollars(), pending: F.email(-38.00))
        #expect(decision == .join(consumptionID: id))
    }

    @Test("Casa al 1 %: 38,38 soles por 10 dólares (a 3,80) todavía se une; 38,40 ya pregunta")
    func casa_bordeDelUnoPorCiento() {
        let (inside, insideID) = decide(dollars(), pending: F.email(-38.38))
        #expect(inside == .join(consumptionID: insideID))
        let (outside, outsideID) = decide(dollars(), pending: F.email(-38.40))
        #expect(outside == .askSameExpense(consumptionID: outsideID))
    }

    @Test("Duda: a 3 % de la conversión se pregunta «¿Es el mismo gasto?»")
    func duda_sePregunta() {
        let (decision, id) = decide(dollars(), pending: F.email(-39.14))
        #expect(decision == .askSameExpense(consumptionID: id))
    }

    @Test("Duda: con una tasa aproximada, ni con la cifra exacta se une solo: se pregunta")
    func duda_tasaAproximada() {
        let (decision, id) = decide(dollars(), pending: F.email(-38.00), rates: Self.approximateRates)
        #expect(decision == .askSameExpense(consumptionID: id))
    }

    @Test("Duda: la tasa es la del día del cargo; el día 16 solo hay la del 15 y se pregunta")
    func duda_otroDiaSinTasaExacta() {
        let late = F.applePay(-10, currency: "USD", day: 16, 9, 0)
        let (decision, id) = decide(late, pending: F.email(-38.00, day: 16))
        #expect(decision == .askSameExpense(consumptionID: id))
    }

    @Test("Duda: con la tasa exacta y la cifra igual, otro comercio no deja unir: cuenta, hora y comercio tienen que casar")
    func duda_comercioDistinto() {
        let (decision, id) = decide(dollars(), pending: F.email(-38.00, merchant: "TAMBO"))
        #expect(decision == .askSameExpense(consumptionID: id))
    }

    @Test("No casa: a más de 4 % de la conversión queda como pendiente propio")
    func noCasa() {
        let (decision, _) = decide(dollars(), pending: F.email(-41.00))
        #expect(decision == .new)
    }

    @Test("No casa: sin tasas no hay con qué comparar (lo que pasaba antes en la Bandeja)")
    func sinTasas_noCasa() {
        let consumption = InboxMatchLogic.Consumption(F.email(-38.00))
        #expect(InboxMatchLogic.decide(dollars(), pending: [consumption], calendar: F.lima) == .new)
    }

    @Test("Al revés: el correo en soles que llega después de Apple Pay en dólares también se une")
    func alReves_correoTrasApplePay() {
        let (decision, id) = decide(F.email(-38.00), pending: dollars())
        #expect(decision == .join(consumptionID: id))
    }

    @Test("La lista de la Bandeja pregunta por la pareja en otra moneda (antes no la veía)")
    func lista_preguntaLaPareja() {
        let entries = [dollars(), F.email(-39.14)].enumerated().map { index, candidate in
            InboxSameExpensePairing.Entry(
                consumption: InboxMatchLogic.Consumption(candidate), isPlain: true,
                createdAt: F.at(day: 15, 9 + index), key: "k\(index)")
        }
        let withRates = InboxSameExpensePairing.pairs(entries, distinct: [], rates: Self.rates, calendar: F.lima)
        #expect(withRates.count == 1)
        #expect(withRates.first?.level == .doubtful)
        #expect(InboxSameExpensePairing.pairs(entries, distinct: [], calendar: F.lima).isEmpty, "sin tasas, nada")
    }

    // MARK: - Planificados

    @Test("Planificado en soles y cargo en dólares: con la tasa del día se pregunta, nunca se une solo")
    func planificado_otraMonedaPregunta() {
        let planned = BandejaPlanificadoMatchLogic.Planned(
            paymentID: UUID(), name: "Starbucks", aliases: ["Starbucks"], amount: -38.00, currencyCode: "PEN",
            isEstimate: false, accountID: F.bcpVisa, occurrence: F.at(day: 15, 12))
        let arrival = BandejaPlanificadoMatchLogic.Arrival(
            amount: -10, currencyCode: "USD", date: F.at(day: 15, 9), accountID: F.bcpVisa, merchants: ["Starbucks"],
            sources: [.applePay])
        let match = BandejaPlanificadoMatchLogic.best(for: arrival, among: [planned], rates: Self.rates, calendar: F.lima)
        #expect(match?.level == .doubtful)
        #expect(BandejaPlanificadoMatchLogic.best(for: arrival, among: [planned], calendar: F.lima) == nil,
                "sin tasas no casaba")
    }

    // MARK: - Cableado

    /// Cada llamador del emparejador en la Bandeja le pasa las tasas: si una se pierde, el cargo en otra moneda vuelve a no
    /// unirse ni preguntarse sin ningún rojo de lógica.
    @Test("Los cuatro llamadores de la Bandeja pasan tasas, y las de la app son las del día con su calidad")
    func cableado() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        func source(_ path: String) throws -> String {
            try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
                .components(separatedBy: .newlines)
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.hasPrefix("//") && !$0.hasPrefix("///") }
                .joined(separator: " ")
        }
        let arrival = try source("Yala/App/Services/InboxArrivalJoin.swift")
        #expect(arrival.contains("InboxMatchLogic.decide(candidate, pending: consumptions, rates: rates, calendar: calendar)"))
        #expect(arrival.contains("rates: InboxMatchLogic.RateConverter? = InboxArrivalJoin.appRates()"))
        #expect(arrival.contains("now: now, calendar: calendar, rates: rates, outcome: &outcome)"))
        #expect(arrival.contains("convertChecked(Decimal(amount), from: from, to: to, on: date)"))
        #expect(arrival.contains("isExactRate: converted.quality.isExact"))
        let planned = try source("Yala/App/Services/InboxPlannedJoin.swift")
        #expect(planned.contains("among: targets.map(\\.planned), rates: rates, calendar: calendar)"))
        let inbox = try source("Yala/App/ViewModels/InboxViewModel.swift")
        #expect(inbox.contains("distinct: InboxSameExpenseDistinct.pairs(distinctDefaults), rates: InboxArrivalJoin.appRates(),"))
        #expect(inbox.contains("rates: InboxArrivalJoin.appRates(), calendar: calendar)"))
        #expect(inbox.contains("with: entries[holder].consumption, rates: rates,"))
    }
}
