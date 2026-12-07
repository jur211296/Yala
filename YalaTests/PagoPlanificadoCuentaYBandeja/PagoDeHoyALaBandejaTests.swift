//
//  PagoDeHoyALaBandejaTests.swift
//  YalaTests
//
//  Un pago planificado que vence hoy aparece en la Bandeja al guardarlo (encargo del 7-dic-2026, lo vio Jürgen en
//  TestFlight). Antes, el borrador de un vencido solo se creaba al arrancar la app y al volver del fondo
//  (`AppBootstrapper` → `processDuePayments`); guardar, editar o reanudar no lo llamaban, y el pago de hoy no salía
//  hasta cerrar Yala del todo. Aquí: crear desde el asistente, desde el guiado de Yala IA, editar y reanudar dejan un
//  borrador pendiente en el acto, uno solo (repetir el proceso del arranque no crea un gemelo), y un pago que vence otro
//  día no deja nada. El paso a la Bandeja va una vuelta del main actor después del guardado
//  (`ScheduledPaymentEditorViewModel.bandejaTrasGuardar`), así que cada caso lo espera antes de mirar; y «Hacer
//  recurrente» de un registro de hoy no deja el gemelo del registro. En su propio fichero porque pide `makeTestContext()`.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Pago planificado · el de hoy entra en la Bandeja al guardarlo", .serialized)
struct PagoDeHoyALaBandejaTests {

    private struct Escena {
        let context: ModelContext
        let cuenta: Account
        let categoria: YalaCategory
        let subcategoria: Subcategory
    }

    private func montar() throws -> Escena {
        let context = try makeTestContext()
        iCloudSyncService.shared._testReset()
        #expect(!PersonalRemindersPause.isPaused(), "Con «Solo grupos» en pausa no se crea nada: el caso no mediría.")
        let cuenta = makeTestAccount(context: context, name: "BCP", currencyCode: "PEN")
        let categoria = makeTestCategory(context: context, name: "Hogar")
        let subcategoria = makeTestSubcategory(context: context, name: "Luz", category: categoria)
        try context.save()
        return Escena(context: context, cuenta: cuenta, categoria: categoria, subcategoria: subcategoria)
    }

    /// Un pago de una sola vez con la fecha que se pida (hoy, por defecto).
    private func borrador(_ e: Escena, dentroDe dias: Int = 0) -> FirstScheduledPaymentDraft {
        let calendario = Calendar.current
        var draft = FirstScheduledPaymentDraft()
        draft.subcategoryID = e.subcategoria.persistentModelID
        draft.name = "PRUEBA-Luz"
        draft.frequency = .once
        draft.date = calendario.date(byAdding: .day, value: dias, to: calendario.startOfDay(for: .now)) ?? .now
        draft.reminder = FirstScheduledPaymentFlowLogic.Reminder.none
        return draft
    }

    private func crearDesdeElAsistente(_ e: Escena, dentroDe dias: Int = 0, activo: Bool = true) async throws
        -> ScheduledPayment {
        var extras = ScheduledPaymentWizardExtras()
        extras.accountID = e.cuenta.persistentModelID
        extras.isActive = activo
        let pago = try AsistentePagoPlanificadoCreador.crear(
            borrador(e, dentroDe: dias), monto: 85, compartido: nil, miParte: 0, extras: extras,
            defaultCurrencyCode: "PEN", in: e.context)
        await esperarLaBandeja()
        return pago
    }

    /// El paso a la Bandeja del último guardado, que va una vuelta del main actor después.
    private func esperarLaBandeja() async {
        await ScheduledPaymentEditorViewModel.bandejaTrasGuardar?.value
    }

    private func pendientes(de pago: ScheduledPayment, _ context: ModelContext) throws -> [InboxDraft] {
        let id = pago.id.uuidString
        return try context.fetch(FetchDescriptor<InboxDraft>(
            predicate: #Predicate { $0.sourceScheduledPaymentID == id && $0.statusRaw == "pending" }))
    }

    // MARK: - Al guardar

    @Test("creado desde el asistente con fecha de hoy: su borrador ya está en la Bandeja, sin relanzar")
    func asistenteHoy() async throws {
        let e = try montar()
        let pago = try await crearDesdeElAsistente(e)
        let borradores = try pendientes(de: pago, e.context)
        #expect(borradores.count == 1)
        #expect(borradores.first?.sourceType == .scheduledPayment)
    }

    @Test("el proceso del arranque, después, no crea un gemelo")
    func sinGemelos() async throws {
        let e = try montar()
        let pago = try await crearDesdeElAsistente(e)
        #expect(ScheduledPaymentDraftService.processDuePayments(context: e.context) == 0)
        #expect(ScheduledPaymentDraftService.processDuePayments(context: e.context) == 0)
        #expect(try pendientes(de: pago, e.context).count == 1)
    }

    @Test("editar el pago de hoy no crea otro borrador")
    func editarNoDuplica() async throws {
        let e = try montar()
        let pago = try await crearDesdeElAsistente(e)
        let viewModel = ScheduledPaymentEditorViewModel()
        viewModel.setContext(e.context, deletionService: EntityDeletionService.shared)
        let id = viewModel.savePayment(
            existing: pago, name: "PRUEBA-Luz editada", amount: 90, note: "", currencyCode: "PEN",
            transactionType: TransactionType.expense.rawValue, paymentCategory: .recurring, account: e.cuenta,
            subcategory: e.subcategoria, selectedTags: [], isRecurring: false, recurrenceType: .monthly,
            recurrenceInterval: 1, paymentDate: pago.nextDueDate, dayOfMonth: nil, selectedWeekdays: [],
            yearlyMonth: nil, yearlyDay: nil, endDate: nil, notifyOnDueDate: false, notifyDaysBefore: 0,
            isActive: true)
        await esperarLaBandeja()
        #expect(id == pago.id)
        #expect(try pendientes(de: pago, e.context).count == 1)
    }

    @Test("guardado pausado y activado después desde el formulario: entra al activarlo")
    func activarDesdeElFormulario() async throws {
        let e = try montar()
        let pago = try await crearDesdeElAsistente(e, activo: false)
        #expect(try pendientes(de: pago, e.context).isEmpty, "Pausado no deja borrador.")
        let viewModel = ScheduledPaymentEditorViewModel()
        viewModel.setContext(e.context, deletionService: EntityDeletionService.shared)
        _ = viewModel.savePayment(
            existing: pago, name: pago.name, amount: pago.amount, note: "", currencyCode: "PEN",
            transactionType: TransactionType.expense.rawValue, paymentCategory: .recurring, account: e.cuenta,
            subcategory: e.subcategoria, selectedTags: [], isRecurring: false, recurrenceType: .monthly,
            recurrenceInterval: 1, paymentDate: pago.nextDueDate, dayOfMonth: nil, selectedWeekdays: [],
            yearlyMonth: nil, yearlyDay: nil, endDate: nil, notifyOnDueDate: false, notifyDaysBefore: 0,
            isActive: true)
        await esperarLaBandeja()
        #expect(try pendientes(de: pago, e.context).count == 1)
    }

    @Test("reanudar desde la lista un pago que toca hoy: su borrador entra en el acto")
    func reanudarDesdeLaLista() async throws {
        let e = try montar()
        let pago = try await crearDesdeElAsistente(e, activo: false)
        let lista = ScheduledPaymentsViewModel()
        lista.setContext(e.context)
        lista.setPaused(pago, paused: false)
        #expect(pago.isActive)
        #expect(try pendientes(de: pago, e.context).count == 1)
    }

    @Test("un pago que vence mañana no deja nada en la Bandeja")
    func manana() async throws {
        let e = try montar()
        let pago = try await crearDesdeElAsistente(e, dentroDe: 1)
        #expect(try pendientes(de: pago, e.context).isEmpty)
    }

    // MARK: - El guiado de Yala IA

    @Test("creado por el guiado de Yala IA con fecha de hoy: también entra en la Bandeja")
    func guiadoDeYalaIA() async throws {
        let e = try montar()
        var answers = ChatGuidedAnswers()
        answers.suggestionKey = ""
        answers.paymentName = "PRUEBA-Agua"
        answers.amount = 40
        answers.frequency = .once
        answers.date = Calendar.current.startOfDay(for: .now)
        answers.accountID = e.cuenta.persistentModelID
        answers.subcategoryID = e.subcategoria.persistentModelID
        answers.currencyCode = "PEN"
        answers.wantsAdvanced = false
        let state = ChatGuidedEngine.start(.scheduledPayment, answers: answers)
        #expect(state.step == .confirm, "El guiado tiene que llegar a la confirmación para crear.")
        let creado = try ChatGuidedCreator.create(state, data: ChatGuidedData(mainCurrency: "PEN"), context: e.context,
                                                  budgetAlertsEnabled: false)
        await esperarLaBandeja()
        let pago = try #require(try e.context.fetch(FetchDescriptor<ScheduledPayment>()).first { $0.id == creado.id })
        #expect(try pendientes(de: pago, e.context).count == 1)
    }

    // MARK: - «Hacer recurrente» de un registro de hoy

    /// El `onSaved` de «Hacer recurrente» (del registro, de la Bandeja o de un gasto de grupo) marca el registro como
    /// primer pago, ya pagado, justo después de guardar. Con el paso a la Bandeja dentro del guardado, el pago aún
    /// vencía hoy y la Bandeja recibía el gemelo del registro que se acababa de apuntar o aprobar.
    @Test("hacer recurrente un registro de hoy: el registro es el primer pago y la Bandeja no recibe su gemelo")
    func hacerRecurrenteNoDejaGemelo() async throws {
        let e = try montar()
        let hoy = Calendar.current.startOfDay(for: .now)
        let registro = makeTestTransaction(context: e.context, amount: -85, date: hoy, account: e.cuenta,
                                           category: e.categoria, subcategory: e.subcategoria)
        try e.context.save()
        let viewModel = ScheduledPaymentEditorViewModel()
        viewModel.setContext(e.context, deletionService: EntityDeletionService.shared)
        let id = try #require(viewModel.savePayment(
            existing: nil, name: "PRUEBA-Luz", amount: 85, note: "", currencyCode: "PEN",
            transactionType: TransactionType.expense.rawValue, paymentCategory: .recurring, account: e.cuenta,
            subcategory: e.subcategoria, selectedTags: [], isRecurring: true, recurrenceType: .monthly,
            recurrenceInterval: 1, paymentDate: hoy, dayOfMonth: Calendar.current.component(.day, from: hoy),
            selectedWeekdays: [], yearlyMonth: nil, yearlyDay: nil, endDate: nil, notifyOnDueDate: false,
            notifyDaysBefore: 0, isActive: true))
        // Lo que hace el `onSaved`, en la misma vuelta del main actor que el guardado.
        let pago = try #require(RecurringFromRecordService.linkAsFirstPayment(registro, paymentID: id, context: e.context))
        await esperarLaBandeja()
        #expect(try pendientes(de: pago, e.context).isEmpty, "La Bandeja recibió el gemelo del registro que es el primer pago.")
        #expect(ScheduledPaymentDraftService.processDuePayments(context: e.context) == 0)
    }

    // MARK: - La regla

    @Test("vence hoy o antes, y activo: solo entonces")
    func regla() throws {
        let calendario = Calendar(identifier: .gregorian)
        let ahora = try #require(calendario.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 15)))
        let hoy = calendario.startOfDay(for: ahora)
        let ayer = try #require(calendario.date(byAdding: .day, value: -1, to: hoy))
        let manana = try #require(calendario.date(byAdding: .day, value: 1, to: hoy))
        let ultimoSegundo = try #require(calendario.date(byAdding: .second, value: -1, to: manana))
        typealias VM = ScheduledPaymentEditorViewModel
        #expect(VM.venceHoyOAntes(isActive: true, nextDueDate: hoy, now: ahora, calendar: calendario))
        #expect(VM.venceHoyOAntes(isActive: true, nextDueDate: ayer, now: ahora, calendar: calendario))
        #expect(VM.venceHoyOAntes(isActive: true, nextDueDate: ultimoSegundo, now: ahora, calendar: calendario))
        #expect(!VM.venceHoyOAntes(isActive: true, nextDueDate: manana, now: ahora, calendar: calendario))
        #expect(!VM.venceHoyOAntes(isActive: false, nextDueDate: hoy, now: ahora, calendar: calendario))
    }
}
