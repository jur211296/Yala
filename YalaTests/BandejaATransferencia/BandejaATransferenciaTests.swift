//
//  BandejaATransferenciaTests.swift
//  YalaTests
//
//  YAL-362: un movimiento detectado en la Bandeja se guarda como transferencia entre dos cuentas, con el mismo par que
//  crea Nuevo registro. Lo que fija: no suma a gastos ni a ingresos, los saldos cuadran, la otra pierna que también llegó
//  a la Bandeja no se guarda dos veces (editor y lote) y un gasto o un ingreso se siguen guardando igual.
//  Fichero aparte a propósito: `makeTestContext()` reusa el container por `#fileID`.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

// MARK: - Lógica pura

@Suite("Bandeja a transferencia — dirección, importes y otra pierna")
struct BandejaATransferenciaLogicTests {

    @Test func unCargoEsElOrigen_unAbonoElDestino() {
        #expect(BandejaATransferenciaLogic.borradorEsSalida(importe: -50))
        #expect(!BandejaATransferenciaLogic.borradorEsSalida(importe: 50))
    }

    @Test func conLaMismaMoneda_saleYEntraLoMismo() throws {
        let importes = try #require(BandejaATransferenciaLogic.importes(
            detectado: -50, borradorEsSalida: true, mismaMoneda: true, otraPierna: nil, convertido: nil))
        #expect(importes.origen == 50)
        #expect(importes.destino == 50)
    }

    private func pierna(_ id: Int, _ importe: Double, cuenta: String, dia: String = "2026-12-14", moneda: String = "PEN")
        -> BandejaATransferenciaLogic.Pierna {
        BandejaATransferenciaLogic.Pierna(id: id, dia: dia, importe: importe, moneda: moneda, cuenta: cuenta, nota: "")
    }

    @Test func laOtraPierna_esLaEntradaDelMismoDiaEnLaCuentaDeEnfrente() {
        let borrador = pierna(-1, -50, cuenta: "A")
        let pendientes = [pierna(0, 50, cuenta: "B"), pierna(1, 50, cuenta: "C"), pierna(2, -50, cuenta: "B")]
        #expect(BandejaATransferenciaLogic.otraPierna(de: borrador, cuentaDeEnfrente: "B", entre: pendientes) == 0)
    }

    /// Regla conservadora: con dos candidatas iguales no se elige ninguna.
    @Test func conDosCandidatasIguales_noHayOtraPierna() {
        let borrador = pierna(-1, -50, cuenta: "A")
        let pendientes = [pierna(0, 50, cuenta: "B"), pierna(1, 50, cuenta: "B")]
        #expect(BandejaATransferenciaLogic.otraPierna(de: borrador, cuentaDeEnfrente: "B", entre: pendientes) == nil)
    }

    @Test func otroDia_otroImporte_oElMismoSigno_noSonLaOtraPierna() {
        let borrador = pierna(-1, -50, cuenta: "A")
        for candidata in [pierna(0, 50, cuenta: "B", dia: "2026-12-13"), pierna(0, 49, cuenta: "B"), pierna(0, -50, cuenta: "B")] {
            #expect(BandejaATransferenciaLogic.otraPierna(de: borrador, cuentaDeEnfrente: "B", entre: [candidata]) == nil)
        }
    }

    @Test func laMarca_seApuntaSeLeeYSeRetira() {
        let defaults = makeIsolatedDefaults(prefix: "BandejaATransferenciaLogicTests")
        let cuenta = UUID()
        BandejaTransferenciaMarca.apuntar(clave: "k1", contraparte: cuenta, defaults: defaults)
        #expect(BandejaTransferenciaMarca.contraparte(clave: "k1", defaults: defaults) == cuenta)
        #expect(BandejaTransferenciaMarca.contraparte(clave: "k2", defaults: defaults) == nil)
        BandejaTransferenciaMarca.retirar(clave: "k1", defaults: defaults)
        #expect(BandejaTransferenciaMarca.contraparte(clave: "k1", defaults: defaults) == nil)
    }
}

// MARK: - Guardar como transferencia

@MainActor
@Suite("Bandeja a transferencia — guardar", .serialized)
struct BandejaATransferenciaGuardarTests {

    private struct Escena {
        let context: ModelContext
        let bcp: Account
        let ahorros: Account
        let comida: Subcategory
    }

    private func escena() throws -> Escena {
        let context = try makeTestContext()
        DraftService.shared.setContext(context)
        let bcp = makeTestAccount(context: context, name: "BCP")
        let ahorros = makeTestAccount(context: context, name: "Ahorros")
        let category = makeTestCategory(context: context, name: "Comida")
        let comida = makeTestSubcategory(context: context, name: "Restaurantes", category: category)
        try context.save()
        return Escena(context: context, bcp: bcp, ahorros: ahorros, comida: comida)
    }

    private var hoy: Date { Calendar.current.startOfDay(for: .now).addingTimeInterval(9 * 3600) }

    private func borrador(_ amount: Double, en cuenta: Account, sub: Subcategory?, _ escena: Escena,
                          nota: String = "Traspaso") throws -> InboxDraft {
        let draft = InboxDraft(note: nota, amount: amount, date: hoy, account: cuenta, subcategory: sub, needsUserInput: [])
        escena.context.insert(draft)
        try escena.context.save()
        return draft
    }

    /// Marca el borrador como lo deja el editor con «Aprobar luego».
    private func marcar(_ draft: InboxDraft, hacia contraparte: Account) throws {
        try DraftService.shared.setTransferMark(
            on: draft, asTransfer: true, counterparty: contraparte, isOutflow: (draft.amount ?? 0) < 0)
        try DraftService.shared.saveDraft(draft)
    }

    private func limpiar(_ drafts: [InboxDraft]) {
        for draft in drafts { BandejaTransferenciaMarca.retirar(clave: ClaveBorrador.de(draft.createdAt)) }
        DraftService.shared.setContext(nil)
    }

    private func registros(_ context: ModelContext) throws -> [TransactionItem] {
        try context.fetch(FetchDescriptor<TransactionItem>())
    }

    private func saldo(_ cuenta: Account, _ txs: [TransactionItem]) -> Double {
        txs.filter { $0.account?.persistentModelID == cuenta.persistentModelID }.reduce(0) { $0 + $1.amount }
    }

    /// Lo que suma a gastos o ingresos: los registros sin ajuste de saldo (`balanceAdjustmentType == nil`).
    private func cuentanComoGastoOIngreso(_ txs: [TransactionItem]) -> [TransactionItem] {
        txs.filter { $0.balanceAdjustmentType == nil }
    }

    private func esParDeTransferencia(_ txs: [TransactionItem]) -> Bool {
        guard txs.count == 2, let pairID = txs.first?.transferPairID, !pairID.isEmpty else { return false }
        return txs.allSatisfy {
            $0.transferPairID == pairID && $0.balanceAdjustmentType == TransactionItem.adjustmentTypeTransfer
                && $0.subcategory?.systemRole == .transfer
        }
    }

    @Test func unCargo_seGuardaComoTransferencia_queNoSumaYCuadra() throws {
        let e = try escena()
        let draft = try borrador(-50, en: e.bcp, sub: e.comida, e)
        defer { limpiar([draft]) }

        let leg = try DraftService.shared.approveDraftAsTransfer(
            draft, counterparty: e.ahorros, currencyConverter: CurrencyConverter())

        let txs = try registros(e.context)
        #expect(esParDeTransferencia(txs))
        #expect(cuentanComoGastoOIngreso(txs).isEmpty)
        #expect(saldo(e.bcp, txs) == -50)
        #expect(saldo(e.ahorros, txs) == 50)
        #expect(txs.reduce(0) { $0 + $1.amount } == 0)
        // El borrador sale de Pendientes con SU pata: la salida de su cuenta.
        #expect(draft.status == .approved)
        #expect(draft.approvedTransaction?.persistentModelID == leg.persistentModelID)
        #expect(leg.account?.persistentModelID == e.bcp.persistentModelID)
        #expect(leg.amount == -50)
    }

    @Test func unAbono_haceDeSuCuentaElDestino() throws {
        let e = try escena()
        let draft = try borrador(80, en: e.ahorros, sub: nil, e)
        defer { limpiar([draft]) }

        let leg = try DraftService.shared.approveDraftAsTransfer(
            draft, counterparty: e.bcp, currencyConverter: CurrencyConverter())

        let txs = try registros(e.context)
        #expect(esParDeTransferencia(txs))
        #expect(saldo(e.bcp, txs) == -80)
        #expect(saldo(e.ahorros, txs) == 80)
        #expect(leg.account?.persistentModelID == e.ahorros.persistentModelID)
        #expect(leg.amount == 80)
    }

    /// Las dos piernas en la Bandeja: la del abono se detecta y, emparejada, sale con la otra pata. Dos registros, no cuatro.
    @Test func conLasDosPiernasEnLaBandeja_noQuedaDuplicada() throws {
        let e = try escena()
        let cargo = try borrador(-120, en: e.bcp, sub: e.comida, e, nota: "TRANSF A AHORROS")
        let abono = try borrador(120, en: e.ahorros, sub: nil, e, nota: "TRANSF DE BCP")
        defer { limpiar([cargo, abono]) }

        let facts = try #require(DraftService.TransferLegFacts(cargo))
        let partner = try #require(DraftService.shared.transferPartner(for: facts, of: cargo, counterparty: e.ahorros))
        #expect(partner.persistentModelID == abono.persistentModelID)

        try DraftService.shared.approveDraftAsTransfer(
            cargo, counterparty: e.ahorros, partner: partner, currencyConverter: CurrencyConverter())

        let txs = try registros(e.context)
        #expect(esParDeTransferencia(txs))
        #expect(cargo.status == .approved)
        #expect(abono.status == .approved)
        #expect(abono.approvedTransaction?.account?.persistentModelID == e.ahorros.persistentModelID)
        #expect(abono.approvedTransaction?.amount == 120)
    }

    /// Selección múltiple / «Guardar los listos»: el marcado se guarda como transferencia y absorbe su otra pierna del lote.
    @Test func enLote_elMarcadoEsTransferencia_yAbsorbeLaOtraPierna() throws {
        let e = try escena()
        let cargo = try borrador(-30, en: e.bcp, sub: e.comida, e)
        let abono = try borrador(30, en: e.ahorros, sub: e.comida, e)
        let gasto = try borrador(-12, en: e.bcp, sub: e.comida, e, nota: "Café")
        defer { limpiar([cargo, abono, gasto]) }
        try marcar(cargo, hacia: e.ahorros)

        let outcome = try DraftService.shared.bulkApproveOutcome(
            [cargo, abono, gasto], currencyConverter: CurrencyConverter())

        let txs = try registros(e.context)
        #expect(txs.count == 3)
        #expect(esParDeTransferencia(txs.filter { $0.balanceAdjustmentType != nil }))
        #expect(cuentanComoGastoOIngreso(txs).map(\.amount) == [-12])
        #expect([cargo, abono, gasto].allSatisfy { $0.status == .approved })
        #expect(outcome.skippedPossibleDuplicates.isEmpty)
    }

    @Test func enLote_sinOtraPierna_tambienEsTransferencia() throws {
        let e = try escena()
        let cargo = try borrador(-30, en: e.bcp, sub: e.comida, e)
        defer { limpiar([cargo]) }
        try marcar(cargo, hacia: e.ahorros)

        _ = try DraftService.shared.bulkApproveOutcome([cargo], currencyConverter: CurrencyConverter())

        let txs = try registros(e.context)
        #expect(esParDeTransferencia(txs))
        #expect(saldo(e.ahorros, txs) == 30)
    }

    /// Deslizar pasa por `approveDraft`: un marcado con su cuenta de enfrente se guarda como transferencia.
    @Test func approveDraft_conLaMarca_guardaLaTransferencia() throws {
        let e = try escena()
        let cargo = try borrador(-45, en: e.bcp, sub: e.comida, e)
        defer { limpiar([cargo]) }
        try marcar(cargo, hacia: e.ahorros)

        _ = try DraftService.shared.approveDraft(cargo, currencyConverter: CurrencyConverter())

        #expect(esParDeTransferencia(try registros(e.context)))
    }

    /// En otro teléfono el borrador llega marcado sin la cuenta de enfrente: no se adivina, se pide.
    @Test func sinLaCuentaDeEnfrente_noSeGuardaNada() throws {
        let e = try escena()
        let cargo = try borrador(-45, en: e.bcp, sub: e.comida, e)
        defer { limpiar([cargo]) }
        try marcar(cargo, hacia: e.ahorros)
        BandejaTransferenciaMarca.retirar(clave: ClaveBorrador.de(cargo.createdAt))

        #expect(throws: DraftServiceError.self) {
            _ = try DraftService.shared.approveDraft(cargo, currencyConverter: CurrencyConverter())
        }
        #expect(try registros(e.context).isEmpty)
        #expect(cargo.status == .pending)
    }

    @Test func laMismaCuentaEnLosDosLados_noSeGuarda() throws {
        let e = try escena()
        let cargo = try borrador(-45, en: e.bcp, sub: e.comida, e)
        defer { limpiar([cargo]) }

        #expect(throws: DraftServiceError.self) {
            _ = try DraftService.shared.approveDraftAsTransfer(cargo, counterparty: e.bcp, currencyConverter: CurrencyConverter())
        }
        #expect(try registros(e.context).isEmpty)
    }

    /// Volver a gasto quita la marca: la cuenta de enfrente apuntada se olvida.
    @Test func quitarLaMarca_olvidaLaCuentaDeEnfrente() throws {
        let e = try escena()
        let cargo = try borrador(-45, en: e.bcp, sub: e.comida, e)
        defer { limpiar([cargo]) }
        try marcar(cargo, hacia: e.ahorros)
        #expect(DraftService.shared.transferCounterparty(of: cargo)?.persistentModelID == e.ahorros.persistentModelID)

        cargo.subcategory = e.comida
        try DraftService.shared.setTransferMark(on: cargo, asTransfer: false, counterparty: nil, isOutflow: true)
        #expect(DraftService.shared.transferCounterparty(of: cargo) == nil)
        #expect(BandejaTransferenciaMarca.contraparte(clave: ClaveBorrador.de(cargo.createdAt)) == nil)
    }

    // MARK: - Sin regresión

    @Test func unGastoSinMarca_seSigueGuardandoComoGasto() throws {
        let e = try escena()
        let gasto = try borrador(-25, en: e.bcp, sub: e.comida, e, nota: "Cena")
        defer { limpiar([gasto]) }

        let tx = try DraftService.shared.approveDraft(gasto, currencyConverter: CurrencyConverter())

        #expect(try registros(e.context).count == 1)
        #expect(tx.balanceAdjustmentType == nil)
        #expect(tx.transferPairID == nil)
        #expect(tx.amount == -25)
        #expect(tx.subcategory?.persistentModelID == e.comida.persistentModelID)
    }

    @Test func unIngresoSinMarca_seSigueGuardandoComoIngreso() throws {
        let e = try escena()
        let sueldoCat = makeTestCategory(context: e.context, name: "Sueldo", isIncome: true)
        let sueldo = makeTestSubcategory(context: e.context, name: "Planilla", category: sueldoCat)
        let ingreso = try borrador(1_000, en: e.bcp, sub: sueldo, e, nota: "Planilla")
        defer { limpiar([ingreso]) }

        let tx = try DraftService.shared.approveDraft(ingreso, currencyConverter: CurrencyConverter())

        #expect(tx.balanceAdjustmentType == nil)
        #expect(tx.amount == 1_000)
    }
}
