//
//  DevolucionesEBandejaTests.swift
//  YalaTests
//
//  Marcar un ingreso de la Bandeja como devolución de un gasto (propuesta E, pieza 7; YAL-926): aprobado, cuenta igual que
//  uno hecho a mano; sin gasto elegido entra como siempre; y el lote no une nada ni pierde la elección.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Devoluciones · Bandeja", .serialized)
struct DevolucionesEBandejaTests {

    @MainActor
    private final class Escenario {
        let context: ModelContext
        let sueldo: Account
        let ahorros: Account
        let restaurantes: Subcategory
        let salario: Subcategory
        let cena: TransactionItem
        let servicio = DraftService.shared

        init() throws {
            context = try makeTestContext()
            servicio.setContext(context)
            sueldo = makeTestAccount(context: context, name: "Sueldo", currencyCode: "PEN")
            ahorros = makeTestAccount(context: context, name: "Ahorros", currencyCode: "PEN")
            let comida = Yala.Category(name: "Alimentación", colorHex: "#22C55E", isIncome: false)
            let ingresos = Yala.Category(name: "Ingresos", colorHex: "#00AA88", isIncome: true)
            for categoria in [comida, ingresos] { context.insert(categoria) }
            restaurantes = Subcategory(name: "Restaurantes", category: comida)
            salario = Subcategory(name: "Salario", category: ingresos)
            for sub in [restaurantes, salario] { context.insert(sub) }
            cena = TransactionItem(
                date: .now, amount: -100, currencyCode: "PEN", note: "Cena", category: comida, subcategory: restaurantes,
                account: sueldo)
            context.insert(cena)
            try context.save()
        }

        func borrador(_ importe: Double = 85, _ sub: Subcategory? = nil, nota: String = "Yape de Ana") throws -> InboxDraft {
            let draft = InboxDraft(
                note: nota, amount: importe, date: .now, account: ahorros, subcategory: sub,
                needsUserInput: sub == nil ? [DraftInputRequirement.subcategory] : [])
            context.insert(draft)
            try context.save()
            return draft
        }

        func conGasto(_ importe: Double = 85, nota: String = "Yape de Ana") throws -> InboxDraft {
            let draft = try borrador(importe, salario, nota: nota)
            DraftService.apuntarGasto(cena, en: draft)
            try servicio.saveDraft(draft)
            return draft
        }

        func registros() throws -> Int { try context.fetchCount(FetchDescriptor<TransactionItem>()) }
        func miParte() throws -> Double? { try DevolucionesService.resumen(de: cena, context: context)?.miParte }
    }

    // MARK: - Aprobar

    @Test func aprobar_dejaElIngresoUnidoEnLaCuentaDondeLlego() throws {
        let e = try Escenario()
        let draft = try e.borrador()

        let tx = try e.servicio.approveDraftAsRefund(draft, of: e.cena, currencyConverter: .shared)

        #expect(tx.amount == 85)
        #expect(tx.note == "Yape de Ana")
        #expect(tx.account?.persistentModelID == e.ahorros.persistentModelID)
        #expect(tx.subcategory?.name == "Restaurantes")
        #expect(tx.refundBagID != nil)
        #expect(tx.refundBagID == e.cena.refundBagID)
        #expect(e.cena.amount == -100)
        #expect(try e.miParte() == 15)
        #expect(draft.status == .approved)
        #expect(draft.approvedTransaction?.persistentModelID == tx.persistentModelID)
        #expect(draft.cachedSubcategoryName == DevolucionesEIngresoText.nombre(de: "Cena"))
        #expect(!e.context.hasChanges)
    }

    @Test func aprobar_cuentaIgualQueUnoHechoAMano() throws {
        let e = try Escenario()
        let deLaBandeja = try e.servicio.approveDraftAsRefund(try e.borrador(), of: e.cena, currencyConverter: .shared)

        let vm = NewTransactionViewModel()
        vm.setContext(e.context)
        vm.transactionType = .income
        vm.amountString = "85"
        vm.selectedAccount = e.ahorros
        vm.currencyCode = "PEN"
        vm.elegirGasto(e.cena)
        let aMano = try #require(vm.save(context: e.context)?.first)

        #expect(deLaBandeja.amount == aMano.amount)
        #expect(deLaBandeja.currencyCode == aMano.currencyCode)
        #expect(deLaBandeja.category?.persistentModelID == aMano.category?.persistentModelID)
        #expect(deLaBandeja.subcategory?.persistentModelID == aMano.subcategory?.persistentModelID)
        #expect(deLaBandeja.account?.persistentModelID == aMano.account?.persistentModelID)
        #expect(deLaBandeja.refundBagID == aMano.refundBagID)
        #expect(deLaBandeja.amountInPreferredCurrency == aMano.amountInPreferredCurrency)
        #expect(deLaBandeja.preferredCurrencyCode == aMano.preferredCurrencyCode)
        #expect(try DevolucionesService.devoluciones(de: e.cena, context: e.context).count == 2)
    }

    @Test func sinTocarElBoton_entraComoIngresoNormal() throws {
        let e = try Escenario()
        let draft = try e.borrador(85, e.salario)
        #expect(!draft.requiresApprovalForm)

        let tx = try e.servicio.approveDraft(draft, currencyConverter: .shared)

        #expect(tx.refundBagID == nil)
        #expect(tx.subcategory?.name == "Salario")
        #expect(try e.miParte() == nil || e.miParte() == 100)
    }

    @Test func conElGastoBorrado_noGuardaNada() throws {
        let e = try Escenario()
        let draft = try e.borrador()
        e.context.delete(e.cena)
        try e.context.save()
        let antes = try e.registros()

        #expect(throws: DevolucionesService.Fallo.self) {
            try e.servicio.approveDraftAsRefund(draft, of: e.cena, currencyConverter: .shared)
        }
        #expect(draft.status == .pending)
        #expect(try e.registros() == antes)
    }

    @Test func sinCuenta_noGuardaNada() throws {
        let e = try Escenario()
        let draft = try e.borrador()
        draft.account = nil
        let antes = try e.registros()
        #expect(throws: DraftServiceError.self) {
            try e.servicio.approveDraftAsRefund(draft, of: e.cena, currencyConverter: .shared)
        }
        #expect(draft.status == .pending)
        #expect(e.cena.refundBagID == nil)
        #expect(try e.registros() == antes)
    }

    // MARK: - Guardar y volver

    @Test func guardarSinAprobar_conservaElGastoYNoUneNada() throws {
        let e = try Escenario()
        let draft = try e.conGasto()

        #expect(DraftService.gastoApuntado(de: draft, in: e.context)?.persistentModelID == e.cena.persistentModelID)
        #expect(e.cena.refundBagID == nil)
        #expect(draft.subcategory == nil)
        // En otro teléfono no está el apunte: el ingreso pide su categoría y no entra solo.
        #expect(draft.needsUserInput.contains(DraftInputRequirement.subcategory))
        #expect(!draft.camposQueFaltan.contains(DraftInputRequirement.subcategory))
        #expect(draft.requiresApprovalForm)
    }

    @Test func quitarElGasto_loDejaComoEstaba() throws {
        let e = try Escenario()
        let draft = try e.conGasto()
        draft.subcategory = e.salario
        DraftService.apuntarGasto(nil, en: draft)
        try e.servicio.saveDraft(draft)
        #expect(DraftService.gastoApuntado(de: draft, in: e.context) == nil)
        #expect(!draft.requiresApprovalForm)
        #expect(draft.subcategory?.name == "Salario")
    }

    @Test func reabrirUnoAprobadoSinSuRegistro_vuelveConSuGasto() throws {
        let e = try Escenario()
        let draft = try e.borrador()
        let tx = try e.servicio.approveDraftAsRefund(draft, of: e.cena, currencyConverter: .shared)
        draft.approvedTransaction = nil
        e.context.delete(tx)
        try e.context.save()

        try e.servicio.returnToPending(draft)

        #expect(DraftService.gastoApuntado(de: draft, in: e.context)?.persistentModelID == e.cena.persistentModelID)
        #expect(draft.requiresApprovalForm)
    }

    @Test func siElGastoYaNoExiste_elIngresoPideCategoria() throws {
        let e = try Escenario()
        let draft = try e.conGasto()
        e.context.delete(e.cena)
        try e.context.save()
        #expect(DraftService.gastoApuntado(de: draft, in: e.context) == nil)
        #expect(draft.camposQueFaltan.contains(DraftInputRequirement.subcategory))
    }

    /// «Apuntarlo ahora» reusa el borrador pendiente de la Bandeja: la elección de la persona no se pierde.
    @Test func apuntarAhora_uneElBorradorConSuGasto() throws {
        let e = try Escenario()
        let pago = ScheduledPayment(
            name: "Yape de Ana", amount: 85, currencyCode: "PEN", account: e.ahorros, subcategory: e.salario,
            nextDueDate: Calendar.current.startOfDay(for: .now),
            dayOfMonth: Calendar.current.component(.day, from: .now))
        pago.transactionType = "income"
        e.context.insert(pago)
        let draft = ScheduledPaymentDraftService.createDraftForOccurrence(
            from: pago, date: pago.nextDueDate, context: e.context)
        try e.context.save()
        DraftService.apuntarGasto(e.cena, en: draft)
        try e.servicio.saveDraft(draft)

        let tx = try #require(try ScheduledPaymentPayNow.recordPaymentNow(
            pago, occurrence: pago.nextDueDate, amount: 85, draftService: e.servicio, currencyConverter: .shared,
            context: e.context))

        #expect(draft.status == .approved)
        #expect(tx.refundBagID != nil)
        #expect(tx.refundBagID == e.cena.refundBagID)
        #expect(tx.subcategory?.name == "Restaurantes")
    }

    @Test func unGastoNuncaLlevaGastoApuntado() throws {
        let e = try Escenario()
        let draft = try e.conGasto()
        draft.amount = -85
        #expect(!draft.tieneGastoApuntado)
        #expect(!draft.requiresApprovalForm)
    }

    // MARK: - El lote

    @Test func aprobarVarios_noUneNadaYDejaElDeLaEleccion() throws {
        let e = try Escenario()
        let normal = try e.borrador(40, e.salario, nota: "Pago de Luis")
        let elegido = try e.conGasto()

        let guardados = try e.servicio.bulkApprove([normal, elegido], currencyConverter: .shared)

        #expect(guardados.count == 1)
        #expect(guardados.first?.refundBagID == nil)
        #expect(normal.status == .approved)
        #expect(elegido.status == .pending)
        #expect(e.cena.refundBagID == nil)
        #expect(DraftService.gastoApuntado(de: elegido, in: e.context) != nil)
    }

    @Test func categoriaEnLote_sueltaElGasto() throws {
        let e = try Escenario()
        let draft = try e.conGasto()
        try e.servicio.bulkUpdateSubcategory([draft], subcategory: e.salario)
        #expect(!draft.tieneGastoApuntado)
        #expect(!draft.requiresApprovalForm)
    }

    // MARK: - Lo que dicen la hoja y la Bandeja

    @Test func laVistaPrevia_cuentaLasDemasDevoluciones() throws {
        let e = try Escenario()
        _ = try e.servicio.approveDraftAsRefund(try e.borrador(40), of: e.cena, currencyConverter: .shared)
        let elegido = GastoElegidoEnBandeja(e.cena, context: e.context)
        let previa = try #require(elegido.previa(importe: 45, divisa: "PEN", fecha: .now))
        #expect(previa.antes == 60)
        #expect(previa.despues == 15)
        #expect(elegido.previa(importe: nil, divisa: "PEN", fecha: .now) == nil)
    }

    @Test func loQueSigueEnLaBandeja_noDiceQueFalteLaCategoria() throws {
        let e = try Escenario()
        let draft = try e.conGasto()
        let linea = try #require(InboxSaveReadyLogic.leftoverLine([draft]))
        #expect(linea == L10n.Inbox.stillPending(1))
    }

    // MARK: - El apunte

    @Test func elApunte_guardaLeeRetiraYNoCreceSinFin() {
        let defaults = makeIsolatedDefaults(prefix: "DevolucionesEBandejaTests")
        let gasto = BandejaDevolucionMarca.Gasto(createdAt: .now, syncID: UUID(), date: .now, amount: -100)
        BandejaDevolucionMarca.apuntar(clave: "a", gasto: gasto, defaults: defaults)
        #expect(BandejaDevolucionMarca.gasto(clave: "a", defaults: defaults) == gasto)
        BandejaDevolucionMarca.retirar(clave: "a", defaults: defaults)
        #expect(BandejaDevolucionMarca.gasto(clave: "a", defaults: defaults) == nil)
        for i in 0...BandejaDevolucionMarca.limite {
            BandejaDevolucionMarca.apuntar(clave: "k\(i)", gasto: gasto, defaults: defaults)
        }
        #expect(defaults.dictionary(forKey: BandejaDevolucionMarca.key)?.count == BandejaDevolucionMarca.limite)
    }
}
