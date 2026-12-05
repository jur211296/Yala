//
//  BandejaGemelosClaveTests.swift
//  YalaTests
//
//  Lote nocturno A de 2.3.1 · dos cobros de Apple Pay de la misma tanda pueden nacer en el mismo milisegundo. La Bandeja
//  los reconocía solo por origen e instante de llegada, así que un «No es ese pago» o un «Son distintos» de uno valía
//  también para su gemelo. Desde este lote la clave lleva además la fecha del cobro y su importe (la de
//  `BandejaIAParejas.clave`), y lo contestado antes con la clave vieja se sigue leyendo.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Lote nocturno A · la Bandeja distingue a dos cobros de la misma tanda", .serialized)
@MainActor
struct BandejaGemelosClaveTests {

    private let llegada = Date(timeIntervalSinceReferenceDate: 815_000_000)

    /// Dos cobros de Apple Pay que llegan en el mismo milisegundo, con su fecha y su importe.
    private func gemelos(in context: ModelContext) throws -> (InboxDraft, InboxDraft) {
        let account = makeTestAccount(context: context)
        let primero = InboxDraft(note: "Wong", amount: -14.80, date: llegada.addingTimeInterval(-600), account: account,
                                 sourceType: .applePay)
        let segundo = InboxDraft(note: "Starbucks", amount: -12.72, date: llegada.addingTimeInterval(-300),
                                 account: account, sourceType: .applePay)
        primero.createdAt = llegada
        segundo.createdAt = llegada
        context.insert(primero)
        context.insert(segundo)
        try context.save()
        return (primero, segundo)
    }

    @Test("Los gemelos tienen la misma llegada y claves distintas")
    func gemelos_tienenClavesDistintas() throws {
        let context = try makeTestContext()
        let (primero, segundo) = try gemelos(in: context)
        #expect(InboxSameExpenseDistinct.arrivalKey(of: primero) == InboxSameExpenseDistinct.arrivalKey(of: segundo),
                "El escenario: los dos nacen en el mismo milisegundo.")
        #expect(InboxSameExpenseDistinct.draftKey(of: primero) != InboxSameExpenseDistinct.draftKey(of: segundo))
        // La capa de IA guarda con la misma clave, sin cambiar de formato.
        #expect(BandejaIAParejas.clave(of: primero) == InboxSameExpenseDistinct.draftKey(of: primero))
        #expect(BandejaIAParejas.clave(of: primero) == BandejaIAParejas.clave(
            draftKey: InboxSameExpenseDistinct.arrivalKey(of: primero), fecha: primero.effectiveDate,
            importe: primero.amount))
    }

    @Test("«No es ese pago» al primero no alcanza al segundo")
    func noEsEsePago_alPrimero_noAlcanzaAlSegundo() throws {
        let context = try makeTestContext()
        let (primero, segundo) = try gemelos(in: context)
        let defaults = makeIsolatedDefaults(prefix: "loteNocturnoA.gemelos")
        let pago = UUID()

        InboxPlannedDistinct.markDistinct([primero], paymentID: pago, defaults)
        let contestado = InboxPlannedDistinct.pairs(defaults)

        #expect(InboxPlannedDistinct.isAnswered(primero, paymentID: pago, in: contestado))
        #expect(!InboxPlannedDistinct.isAnswered(segundo, paymentID: pago, in: contestado),
                "El «No» del primero se llevó también la pregunta del segundo.")
        #expect(!InboxPlannedDistinct.isAnswered(primero, paymentID: UUID(), in: contestado),
                "Solo ese pago: otro planificado se sigue preguntando.")
    }

    @Test("Lo contestado con la clave vieja se sigue respetando")
    func respuestaVieja_seSigueLeyendo() throws {
        let context = try makeTestContext()
        let (primero, _) = try gemelos(in: context)
        let pago = UUID()
        let vieja: Set<String> = [InboxPlannedDistinct.pairKey(
            draftKey: InboxSameExpenseDistinct.arrivalKey(of: primero), paymentID: pago)]
        #expect(InboxPlannedDistinct.isAnswered(primero, paymentID: pago, in: vieja),
                "Una respuesta guardada antes del cambio volvería a preguntar.")
    }

    @Test("«Son distintos» de una pareja no apaga la pregunta de la otra pareja con un gemelo")
    func sonDistintos_soloEsaPareja() throws {
        let context = try makeTestContext()
        let (primero, segundo) = try gemelos(in: context)
        let correo = InboxDraft(note: "WONG", amount: -14.80, date: llegada.addingTimeInterval(-600),
                                account: primero.account, sourceType: .emailAlert)
        correo.createdAt = llegada.addingTimeInterval(120)
        context.insert(correo)
        try context.save()
        let defaults = makeIsolatedDefaults(prefix: "loteNocturnoA.distintos")

        InboxSameExpenseDistinct.markDistinct([primero, correo], defaults)
        let distintos = InboxSameExpenseDistinct.pairs(defaults)

        func entrada(_ draft: InboxDraft) -> InboxSameExpensePairing.Entry {
            let candidate = InboxMatchLogic.Candidate(
                source: .applePay, amount: draft.amount ?? 0, currencyCode: "PEN", date: draft.effectiveDate,
                hasExactTime: true, accountID: nil, merchant: draft.note)
            return InboxSameExpensePairing.Entry(
                consumption: InboxMatchLogic.Consumption(candidate), isPlain: true, createdAt: draft.createdAt,
                key: InboxSameExpenseDistinct.draftKey(of: draft),
                legacyKey: InboxSameExpenseDistinct.arrivalKey(of: draft))
        }
        #expect(InboxSameExpenseDistinct.isAnswered(entrada(primero), entrada(correo), in: distintos))
        #expect(!InboxSameExpenseDistinct.isAnswered(entrada(segundo), entrada(correo), in: distintos),
                "«Son distintos» del primero con el correo valió también para el segundo.")

        // Con la clave vieja guardada, la pareja se respeta como antes.
        let vieja: Set<String> = [InboxSameExpenseDistinct.pairKey(
            InboxSameExpenseDistinct.arrivalKey(of: primero), InboxSameExpenseDistinct.arrivalKey(of: correo))]
        #expect(InboxSameExpenseDistinct.isAnswered(entrada(primero), entrada(correo), in: vieja))
    }

    /// El cable: sin estas líneas, los casos de arriba prueban los ayudantes y no la Bandeja.
    @Test("La Bandeja pregunta con las dos claves")
    func cableado() throws {
        let source = LoteERepo.codeOnly(try LoteERepo.text("Yala/App/ViewModels/InboxViewModel.swift"))
        #expect(source.contains("InboxPlannedDistinct.isAnswered(drafts[index], paymentID: paymentID, in: answered)"))
        #expect(source.contains("legacyKey: InboxSameExpenseDistinct.arrivalKey(of: draft)"))
        #expect(source.contains("guard !InboxSameExpenseDistinct.isAnswered(a, b, in: distinct) else { continue }"))
    }
}
