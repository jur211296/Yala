//
//  BandejaEmparejarPorImporteTests.swift
//  YalaTests
//
//  Lote L09 (pedido de Jürgen, 2-dic): dos pagos planificados parecidos se emparejan por importe. El caso real: Apple
//  One (-14,58) e iCloud+ (-12,76) planificados y dos cobros «APPLE.COM/BILL» (-14,80 el 1-dic a las 23:50 y -12,72 el
//  2-dic a la 1:00). Antes, iCloud+ no casaba con nada (no comparte palabra con APPLE.COM/BILL) y Apple One se
//  preguntaba con el de -12,72 porque llegó más cerca de su fecha.
//

import Foundation
import Testing

@testable import Yala

@Suite
struct BandejaEmparejarPorImporteTests {

    private typealias Logic = BandejaPlanificadoMatchLogic

    private var lima: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Lima")!
        return calendar
    }

    private func december(_ day: Int, _ hour: Int = 12, _ minute: Int = 0) -> Date {
        var components = DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute)
        components.timeZone = TimeZone(identifier: "America/Lima")
        return lima.date(from: components)!
    }

    private func planned(_ name: String, _ amount: Double, due: Int, isEstimate: Bool = false,
                         aliases: [String] = []) -> Logic.Planned {
        Logic.Planned(paymentID: UUID(), name: name, aliases: aliases, amount: amount, currencyCode: "PEN",
                      isEstimate: isEstimate, occurrence: december(due))
    }

    private func apple(_ amount: Double, on date: Date) -> Logic.Arrival {
        Logic.Arrival(amount: amount, currencyCode: "PEN", date: date, merchants: ["APPLE.COM/BILL"],
                      sources: [.bankEmail])
    }

    // MARK: - Quién: la familia de Apple

    @Test("Un cobro de Apple casa como dudoso con iCloud+, Apple One o Apple Music; nunca fuerte y nunca con otro")
    func appleBill_isDoubtfulForEveryAppleSubscription() {
        for name in ["iCloud+", "iCloud", "Apple One", "Apple Music", "iTunes"] {
            #expect(Logic.identityLevel(merchants: ["APPLE.COM/BILL"], name: name, aliases: []) == .doubtful, "\(name)")
        }
        #expect(Logic.identityLevel(merchants: ["ITUNES.COM/BILL"], name: "iCloud+", aliases: []) == .doubtful)
        #expect(Logic.identityLevel(merchants: ["APPLE.COM/BILL"], name: "Netflix", aliases: []) == .none)
        #expect(Logic.identityLevel(merchants: ["WONG"], name: "iCloud+", aliases: []) == .none)
        // Lo fuerte sigue siendo solo un alias aprendido.
        #expect(Logic.identityLevel(merchants: ["APPLE.COM/BILL"], name: "iCloud+",
                                    aliases: ["APPLE.COM/BILL"]) == .strong)
    }

    // MARK: - El caso de Jürgen

    @Test("Apple One e iCloud+: el cobro de -14,80 es Apple One y el de -12,72 es iCloud+, aunque llegue más cerca de Apple One")
    func appleOneAndICloud_pairByAmount() {
        let appleOne = planned("Apple One", -14.58, due: 2)
        let iCloud = planned("iCloud+", -12.76, due: 1)
        let first = apple(-14.80, on: december(1, 23, 50))
        let second = apple(-12.72, on: december(2, 1, 0))

        let questions = Logic.questions(arrivals: [first, second], planned: [appleOne, iCloud], calendar: lima)
        #expect(questions.count == 2, "una pregunta por cobro")
        #expect(questions.first { $0.arrival == 0 }?.paymentID == appleOne.paymentID, "-14,80 es Apple One")
        #expect(questions.first { $0.arrival == 1 }?.paymentID == iCloud.paymentID, "-12,72 es iCloud+")
        #expect(questions.allSatisfy { $0.level == .doubtful }, "se pregunta: nada se une solo la primera vez")
    }

    @Test("Con solo Apple One planificado, se pregunta por el cobro de importe más parecido, no por el más cercano en días")
    func onlyAppleOne_asksForTheCloserAmount() {
        let appleOne = planned("Apple One", -14.58, due: 2)
        let first = apple(-14.80, on: december(1, 23, 50))
        let second = apple(-12.72, on: december(2, 1, 0))
        let questions = Logic.questions(arrivals: [first, second], planned: [appleOne], calendar: lima)
        #expect(questions.map(\.arrival) == [0])

        // Lo mismo al llegar: entre los dos planificados, el cobro va al del importe más parecido.
        let iCloud = planned("iCloud+", -12.76, due: 1)
        #expect(Logic.best(for: second, among: [appleOne, iCloud], calendar: lima)?.planned.paymentID == iCloud.paymentID)
        #expect(Logic.best(for: first, among: [appleOne, iCloud], calendar: lima)?.planned.paymentID == appleOne.paymentID)
    }

    @Test("Aprendidos los dos, el importe sigue eligiendo: un estimado no se queda con el cobro del otro")
    func bothLearned_estimates_stillPairByAmount() {
        let appleOne = planned("Apple One", -14.58, due: 2, isEstimate: true, aliases: ["APPLE.COM/BILL"])
        let iCloud = planned("iCloud+", -12.76, due: 1, isEstimate: true, aliases: ["APPLE.COM/BILL"])
        let second = apple(-12.72, on: december(2, 1, 0))
        let match = Logic.best(for: second, among: [appleOne, iCloud], calendar: lima)
        #expect(match?.planned.paymentID == iCloud.paymentID)
        #expect(match?.level == .strong)
    }

    // MARK: - Empates

    @Test("Con importes casi iguales (menos de 0,5 % de diferencia), deciden los días")
    func nearlyEqualAmounts_fallBackToDays() {
        let luz = planned("Luz del Sur", -100, due: 15)
        let far = Logic.Arrival(amount: -101, currencyCode: "PEN", date: december(18), merchants: ["LUZ DEL SUR"],
                                sources: [.bankEmail])
        let near = Logic.Arrival(amount: -101.3, currencyCode: "PEN", date: december(15), merchants: ["LUZ DEL SUR"],
                                 sources: [.applePay])
        #expect(Logic.questions(arrivals: [far, near], planned: [luz], calendar: lima).map(\.arrival) == [1])

        // Con una diferencia de importe clara, gana el importe aunque llegue más lejos.
        let clear = Logic.Arrival(amount: -100.2, currencyCode: "PEN", date: december(19), merchants: ["LUZ DEL SUR"],
                                  sources: [.bankEmail])
        #expect(Logic.questions(arrivals: [clear, near], planned: [luz], calendar: lima).map(\.arrival) == [0])
    }

    @Test("Mismo importe y mismo día: queda el primero que llegó, siempre el mismo")
    func fullTie_isStable() {
        let luz = planned("Luz del Sur", -100, due: 15)
        let a = Logic.Arrival(amount: -100, currencyCode: "PEN", date: december(15), merchants: ["LUZ DEL SUR"],
                              sources: [.bankEmail])
        let b = Logic.Arrival(amount: -100, currencyCode: "PEN", date: december(15, 18), merchants: ["LUZ DEL SUR"],
                              sources: [.applePay])
        for _ in 0..<5 {
            #expect(Logic.questions(arrivals: [a, b], planned: [luz], calendar: lima).map(\.arrival) == [0])
        }
    }

    // MARK: - La asignación que menos suma

    private func comparison(_ level: Logic.Level, gap: Double, days: Int = 0) -> Logic.Comparison {
        Logic.Comparison(identity: level, kind: .strong, time: .strong, amount: level, account: .strong,
                         sources: .strong, dayGap: days, amountGap: gap)
    }

    @Test("Si ir por la mejor pareja deja a la otra lejos, se cruzan: menos diferencia total")
    func swaps_whenCrossingLowersTheTotal() {
        let p0 = UUID()
        let p1 = UUID()
        let table: [Int: [UUID: Logic.Comparison]] = [
            0: [p0: comparison(.doubtful, gap: 0.01), p1: comparison(.doubtful, gap: 0.02)],
            1: [p0: comparison(.doubtful, gap: 0.02), p1: comparison(.doubtful, gap: 0.20)],
        ]
        let greedy = [Logic.Pairing(arrival: 0, paymentID: p0, comparison: comparison(.doubtful, gap: 0.01)),
                      Logic.Pairing(arrival: 1, paymentID: p1, comparison: comparison(.doubtful, gap: 0.20))]
        let improved = Logic.improvedBySwaps(greedy, table: table)
        #expect(improved.first { $0.arrival == 0 }?.paymentID == p1)
        #expect(improved.first { $0.arrival == 1 }?.paymentID == p0)
    }

    @Test("No se cruza si así se pierde una pareja fuerte, aunque baje la diferencia")
    func doesNotSwap_awayFromAStrongPair() {
        let p0 = UUID()
        let p1 = UUID()
        let table: [Int: [UUID: Logic.Comparison]] = [
            0: [p0: comparison(.strong, gap: 0.10), p1: comparison(.doubtful, gap: 0.01)],
            1: [p0: comparison(.doubtful, gap: 0.01), p1: comparison(.doubtful, gap: 0.20)],
        ]
        let greedy = [Logic.Pairing(arrival: 0, paymentID: p0, comparison: comparison(.strong, gap: 0.10)),
                      Logic.Pairing(arrival: 1, paymentID: p1, comparison: comparison(.doubtful, gap: 0.20))]
        #expect(Logic.improvedBySwaps(greedy, table: table) == greedy)
    }

    @Test("Una pareja contestada con «No» no entra por el cruce")
    func swaps_neverUseAnExcludedPair() {
        let appleOne = planned("Apple One", -14.58, due: 2)
        let iCloud = planned("iCloud+", -12.76, due: 1)
        let first = apple(-14.80, on: december(1, 23, 50))
        let second = apple(-12.72, on: december(2, 1, 0))
        let questions = Logic.questions(
            arrivals: [first, second], planned: [appleOne, iCloud],
            excluded: { index, paymentID in index == 1 && paymentID == iCloud.paymentID }, calendar: lima)
        #expect(questions.first { $0.arrival == 1 } == nil || questions.first { $0.arrival == 1 }?.paymentID != iCloud.paymentID)
        #expect(questions.first { $0.arrival == 0 }?.paymentID == appleOne.paymentID)
    }
}
