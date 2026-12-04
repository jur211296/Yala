//
//  AvisoBancoMaterializeTests.swift
//  YalaTests
//
//  Del aviso del banco al borrador de la Bandeja, con el caso real de Jürgen (27-nov-2026, sin el titular): «Realizaste
//  un consumo de S/ 69.00 con tu Tarjeta de Crédito BCP en MP*BENINO», tarjeta ************9523. Antes llegaba con
//  «Falta: Cuenta»; con la clase del aviso, va a «BCP Crédito».
//

import Foundation
import SwiftData
import Testing
@testable import Yala

private func avisoBCP(_ extra: [String: Any] = [:]) -> BankEmailDraftDTO {
    var json: [String: Any] = [
        "id": "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb", "received_at_ms": 1_795_833_000_000, "kind": "expense", "amount": 69.0,
        "currency": "PEN", "merchant": "MP*BENINO", "date": "2026-11-27", "bank": "BCP", "account_last4": "9523",
    ]
    json.merge(extra) { _, new in new }
    // swiftlint:disable:next force_try
    let data = try! JSONSerialization.data(withJSONObject: json)
    // swiftlint:disable:next force_try
    return try! JSONDecoder().decode(BankEmailDraftDTO.self, from: data)
}

@Suite("Aviso del banco · caso real BCP ****9523", .serialized)
@MainActor
struct AvisoBancoMaterializeTests {

    /// Donde `materialize` apunta el localizador y la marca: aislado, nunca el de la app.
    private let defaults = makeIsolatedDefaults(prefix: "avisoBancoMaterialize")

    /// Las cuentas de Jürgen que importan al caso, con los tipos que tienen (medidas con el conector el 28-nov).
    private func cuentasDeJurgen(_ context: ModelContext) throws {
        context.insert(Account(name: "BCP Crédito", currencyCode: "PEN", colorHex: "#000", iconName: "creditcard", type: AccountType.creditCard.rawValue))
        context.insert(Account(name: "BCP Débito", currencyCode: "PEN", colorHex: "#000", iconName: "creditcard", type: AccountType.checking.rawValue))
        context.insert(Account(name: "Sip", currencyCode: "PEN", colorHex: "#000", iconName: "creditcard", type: AccountType.checking.rawValue))
        context.insert(Account(name: "Wardaditos", currencyCode: "PEN", colorHex: "#000", iconName: "creditcard", type: AccountType.savings.rawValue))
        try context.save()
    }

    private func borrador(_ context: ModelContext) throws -> InboxDraft {
        try #require(try context.fetch(FetchDescriptor<InboxDraft>()).first)
    }

    @Test func sinLaClase_comoAntes_llegaSinCuenta() throws {
        let context = try makeTestContext()
        try cuentasDeJurgen(context)
        _ = BankEmailDraftService.materialize([avisoBCP()], context: context, defaults: defaults)
        #expect(try borrador(context).account == nil)
    }

    @Test func conLaClaseDelAviso_vaABCPCredito_sinMarcaDeIA() throws {
        let context = try makeTestContext()
        try cuentasDeJurgen(context)
        _ = BankEmailDraftService.materialize([avisoBCP(["account_kind": "credit_card"])], context: context, defaults: defaults)
        let draft = try borrador(context)
        #expect(draft.account?.name == "BCP Crédito")
        #expect(!draft.needsUserInput.contains(DraftInputRequirement.account))
        // Lo eligió el teléfono, no la IA: sin marca.
        #expect(AvisoBancoSugeridos.marca(createdAt: draft.createdAt, defaults: defaults)?.cuenta == nil)
        // Y la notificación de este aviso sabe abrir este borrador.
        #expect(AvisoBancoPush.Localizador.createdAt(mailDraftID: "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb", defaults: defaults) == draft.createdAt)
    }

    @Test func conLoQuePropusoLaIA_lleva_laCuenta_yLaMarca() throws {
        let context = try makeTestContext()
        try cuentasDeJurgen(context)
        _ = BankEmailDraftService.materialize(
            [avisoBCP(["suggested_account": "BCP Crédito", "suggested_account_confidence": 0.9])], context: context, defaults: defaults)
        let draft = try borrador(context)
        #expect(draft.account?.name == "BCP Crédito")
        let marca = AvisoBancoSugeridos.marca(createdAt: draft.createdAt, defaults: defaults)
        #expect(marca?.cuenta == draft.account?.shortcutID.uuidString)
    }

    @Test func sinPro_niCupo_noHayPropuesta_yNoSeInventa() throws {
        // La lectura solo propone con Pro o el cupo de prueba: sin propuesta, la app no pone nada por su cuenta.
        let context = try makeTestContext()
        try cuentasDeJurgen(context)
        _ = BankEmailDraftService.materialize([avisoBCP(["suggested_account_confidence": 0.9])], context: context, defaults: defaults)
        #expect(try borrador(context).account == nil)
    }
}
