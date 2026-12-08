//
//  LogoPagoCompartidoTests.swift
//  YalaTests
//
//  Un pago planificado COMPARTIDO tiene logo (8-dic-2026, lote de arreglos chicos de 2.4). El logo es del pago
//  planificado de la persona: se guarda en él y no viaja al gasto del grupo (ninguna ruta de Grupos lee `brandLogoID`
//  ni `customLogoData`). Fija las tres piezas: el formulario ya no borra el logo al guardar uno compartido
//  (`ScheduledPaymentEditorViewModel.logoEdit`), el asistente guarda el elegido en el resumen
//  (`AsistentePagoPlanificadoCreador`, `ScheduledPaymentWizardExtras`) y la fila «Logo» dice lo mismo en los dos
//  (`MerchantLogoRowValue`). Suite en su propio fichero: pide `makeTestContext()`.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Logo en el pago planificado compartido", .serialized)
@MainActor
struct LogoPagoCompartidoTests {

    private struct Escena {
        let context: ModelContext
        let soles: Account
        let subcategoria: Subcategory
    }

    private func montar() throws -> Escena {
        let context = try makeTestContext()
        iCloudSyncService.shared._testReset()
        let soles = makeTestAccount(context: context, name: "BCP Crédito", currencyCode: "PEN")
        let categoria = makeTestCategory(context: context, name: "Servicios del hogar")
        let subcategoria = makeTestSubcategory(context: context, name: "Internet", category: categoria)
        try context.save()
        return Escena(context: context, soles: soles, subcategoria: subcategoria)
    }

    private func borrador(_ e: Escena) -> FirstScheduledPaymentDraft {
        var draft = FirstScheduledPaymentDraft()
        draft.subcategoryID = e.subcategoria.persistentModelID
        draft.name = "PRUEBA-Internet"
        draft.frequency = .monthly
        // Lejos de hoy: este caso mide el logo, no la Bandeja.
        let hoy = Calendar.current.component(.day, from: .now)
        draft.dayOfMonth = hoy <= 14 ? 28 : 1
        draft.reminder = FirstScheduledPaymentFlowLogic.Reminder.none
        return draft
    }

    private let grupo = ScheduledPaymentGroupPrefill(
        groupZoneID: "PRUEBA-zona-jurpi", currencyCode: "PEN", totalAmount: 89, splitType: .equal,
        participantIDs: [UUID(), UUID()], values: [:])

    @Test("el asistente guarda el logo elegido en un pago compartido")
    func asistente_compartido_guardaElLogo() throws {
        let e = try montar()
        var extras = ScheduledPaymentWizardExtras()
        extras.accountID = e.soles.persistentModelID
        extras.brandLogoID = "movistar"
        let pago = try AsistentePagoPlanificadoCreador.crear(
            borrador(e), monto: 89, compartido: grupo, miParte: 44.5, extras: extras,
            defaultCurrencyCode: "PEN", in: e.context)
        #expect(pago.groupZoneID == "PRUEBA-zona-jurpi", "El escenario no es un pago compartido.")
        #expect(pago.brandLogoID == "movistar")
    }

    @Test("el asistente guarda la foto propia en un pago personal")
    func asistente_personal_guardaLaFoto() throws {
        let e = try montar()
        var extras = ScheduledPaymentWizardExtras()
        extras.accountID = e.soles.persistentModelID
        let foto = Data([0x89, 0x50, 0x4E, 0x47])
        extras.customLogoData = foto
        extras.brandLogoID = SubscriptionBrandCatalog.noneID
        let pago = try AsistentePagoPlanificadoCreador.crear(
            borrador(e), monto: 89, compartido: nil, miParte: 0, extras: extras,
            defaultCurrencyCode: "PEN", in: e.context)
        #expect(pago.customLogoData == foto)
        #expect(pago.customLogoRef != nil, "Una foto nueva estrena referencia para viajar a otro teléfono.")
        #expect(pago.brandLogoID == SubscriptionBrandCatalog.noneID)
    }

    @Test("sin elegir, el asistente no inventa un logo: queda automático")
    func asistente_sinElegir_quedaAutomatico() throws {
        let e = try montar()
        var extras = ScheduledPaymentWizardExtras()
        extras.accountID = e.soles.persistentModelID
        let pago = try AsistentePagoPlanificadoCreador.crear(
            borrador(e), monto: 89, compartido: grupo, miParte: 44.5, extras: extras,
            defaultCurrencyCode: "PEN", in: e.context)
        #expect(pago.brandLogoID == nil)
        #expect(pago.customLogoData == nil)
    }

    @Test("el formulario guarda el logo de un pago compartido que se cambió, y no toca el que no se cambió")
    func formulario_compartido_guardaSoloLoQueCambio() {
        #expect(ScheduledPaymentEditorViewModel.logoEdit("movistar", loaded: nil, isGroupExpense: true) == .some("movistar"))
        #expect(ScheduledPaymentEditorViewModel.logoEdit("movistar", loaded: "movistar", isGroupExpense: true) == .none)
    }

    @Test("«Usar formulario» lleva el logo elegido en el resumen")
    func alFormulario_llevaElLogo() {
        var extras = ScheduledPaymentWizardExtras()
        extras.brandLogoID = "movistar"
        let prefill = AsistentePagoPlanificadoLogica.alFormulario(
            FirstScheduledPaymentDraft(), monto: 89, respondidos: [], compartido: grupo, extras: extras)
        #expect(prefill.extras.brandLogoID == "movistar")
    }

    @Test("la fila «Logo» dice lo mismo en el formulario y en el asistente")
    func filaLogo_texto() {
        #expect(MerchantLogoRowValue.text(brandLogoID: nil, hasCustomPhoto: true, paymentName: "Internet")
                == PagoLogoPropioText.yourPhoto)
        #expect(MerchantLogoRowValue.text(brandLogoID: SubscriptionBrandCatalog.noneID, hasCustomPhoto: false,
                                          paymentName: "Netflix") == L10n.Scheduled.logoNone)
        #expect(MerchantLogoRowValue.text(brandLogoID: "movistar", hasCustomPhoto: false, paymentName: "Internet")
                == "Movistar")
        // Sin elegir y con un nombre del banco: «Automático» con la marca que propone.
        #expect(MerchantLogoRowValue.text(brandLogoID: nil, hasCustomPhoto: false, paymentName: "Netflix")
                == L10n.Scheduled.logoAutoNamed("Netflix"))
    }
}
