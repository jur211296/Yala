//
//  PrestamoBancoEditorView.swift
//  Yala
//
//  El formulario de un préstamo del banco (Cuotas 2.4): monto financiado, TEA, número de cuotas, primer vencimiento,
//  «ya llevo pagadas» y, si el banco cobra otra cuota (desgravamen, seguros), esa cuota y su TCEA. Guarda un pago
//  planificado mensual con la cuota que se paga, que se apaga solo tras la última (`endDate`).
//

import SwiftData
import SwiftUI

struct PrestamoBancoEditorView: View {
    /// `nil` = préstamo nuevo.
    let payment: ScheduledPayment?
    var onSaved: () -> Void = {}
    var onDelete: () -> Void = {}

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(EntityDeletionService.self) private var deletionService
    @Environment(AppPreferences.self) private var appPreferences

    @State private var viewModel = ScheduledPaymentEditorViewModel()
    @State private var nombre = ""
    @State private var montoTexto = ""
    @State private var sinIntereses = false
    @State private var teaTexto = ""
    @State private var cuotas = 24
    @State private var primerVencimiento = Date.now
    @State private var pagadas = 0
    @State private var cuotaBancoTexto = ""
    @State private var cuentaID: PersistentIdentifier?
    @State private var subcategoria: Subcategory?
    @State private var showsCategorias = false
    @State private var asksDelete = false
    @State private var errorMessage: String?
    @State private var cargado = false
    /// El calendario del préstamo tal como se abrió (pagadas, nº de cuotas, primer vencimiento). Si al guardar no cambió,
    /// el pago conserva su próxima fecha y si está activo: un préstamo terminado no se reactiva por cambiarle el nombre.
    @State private var calendarioAlAbrir: PrestamoBancoLogic.Calendario?

    private var calendar: Calendar { .current }

    var body: some View {
        NavigationStack {
            Form {
                prestamoSection
                bancoSection
                pagoSection
                resumenSection
                if let errorMessage {
                    Section { Text(errorMessage).foregroundStyle(Color.hotPink).font(DS.Typography.caption) }
                }
                if payment != nil {
                    Section {
                        Button(L10n.Action.delete, role: .destructive) { asksDelete = true }
                            .accessibilityIdentifier("prestamo_editor_delete")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .yalaScreenBackground(.subtle)
            .navigationTitle(payment == nil ? Cuotas24Text.prestamoNewTitle : Cuotas24Text.prestamoEditTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "xmark", label: L10n.Action.cancel) { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    YalaSaveButton(action: guardar, isDisabled: datos == nil,
                                   disabledHint: Cuotas24Text.prestamoMissing, accessibilityID: "prestamo_editor_save")
                }
            }
            .sheet(isPresented: $showsCategorias) {
                SubcategorySelectorSheet(selectedSubcategory: $subcategoria, transactionType: .expense)
            }
            .alert(L10n.Action.delete, isPresented: $asksDelete) {
                Button(L10n.Action.delete, role: .destructive, action: borrar)
                Button(L10n.Action.cancel, role: .cancel) {}
            }
            .onAppear(perform: cargar)
        }
    }

    // MARK: - Secciones

    private var prestamoSection: some View {
        Section(Cuotas24Text.prestamoLoan) {
            TextField(Cuotas24Text.prestamoName, text: $nombre, prompt: Text(Cuotas24Text.prestamoNamePlaceholder))
                .accessibilityIdentifier("prestamo_editor_name")
            TextField(Cuotas24Text.prestamoPrincipal, text: $montoTexto, prompt: Text(Cuotas24Text.prestamoPrincipal))
                .amountKeyboard()
                .accessibilityIdentifier("prestamo_editor_principal")
            Toggle(Cuotas24Text.prestamoNoInterest, isOn: $sinIntereses)
                .accessibilityIdentifier("prestamo_editor_no_interest")
            if !sinIntereses {
                TextField(Cuotas24Text.prestamoRate, text: $teaTexto, prompt: Text(Cuotas24Text.prestamoRate))
                    .amountKeyboard()
                    .accessibilityIdentifier("prestamo_editor_rate")
            }
            Stepper(value: $cuotas, in: 1...360) {
                HStack {
                    Text(Cuotas24Text.prestamoCount)
                    Spacer()
                    Text("\(cuotas)").monospacedDigit().foregroundStyle(Color(uiColor: .secondaryLabel))
                }
            }
            .accessibilityIdentifier("prestamo_editor_count")
            DatePicker(Cuotas24Text.prestamoFirstDue, selection: $primerVencimiento, displayedComponents: .date)
            Stepper(value: $pagadas, in: 0...max(0, cuotas - 1)) {
                HStack {
                    Text(Cuotas24Text.prestamoAlreadyPaid)
                    Spacer()
                    Text("\(pagadas)").monospacedDigit().foregroundStyle(Color(uiColor: .secondaryLabel))
                }
            }
            .accessibilityIdentifier("prestamo_editor_already_paid")
        }
    }

    private var bancoSection: some View {
        Section {
            TextField(Cuotas24Text.prestamoBankInstallment, text: $cuotaBancoTexto,
                      prompt: Text(cuotaCalculada.map(dinero) ?? Cuotas24Text.prestamoBankInstallment))
                .amountKeyboard()
                .accessibilityIdentifier("prestamo_editor_bank_installment")
        } header: {
            Text(Cuotas24Text.prestamoBank)
        } footer: {
            Text(Cuotas24Text.prestamoBankInstallmentFooter)
        }
    }

    private var pagoSection: some View {
        Section {
            Picker(Cuotas24Text.prestamoAccount, selection: $cuentaID) {
                Text(Cuotas24Text.prestamoChooseAccount).tag(PersistentIdentifier?.none)
                ForEach(viewModel.activeAccounts) { account in
                    Text(account.name).tag(Optional(account.persistentModelID))
                }
            }
            .accessibilityIdentifier("prestamo_editor_account")
            Button {
                showsCategorias = true
            } label: {
                HStack {
                    Text(Cuotas24Text.prestamoCategory).foregroundStyle(.primary)
                    Spacer()
                    Text(subcategoria?.name ?? Cuotas24Text.editorChooseCategory)
                        .foregroundStyle(Color(uiColor: .secondaryLabel))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder
    private var resumenSection: some View {
        if let datos, let plan = datos.plan {
            Section {
                fila(Cuotas24Text.prestamoCalculated, dinero(plan.cuota), id: "prestamo_editor_calculated")
                fila(Cuotas24Text.prestamoInterestTotal, dinero(plan.interesTotal), id: "prestamo_editor_interest")
                if PrestamoBancoLogic.esCuotaDelBanco(datos), let tcea = PrestamoBancoLogic.tcea(datos) {
                    Text(Cuotas24Text.prestamoTCEA(Cuotas24Text.percent(tcea)))
                        .accessibilityIdentifier("prestamo_editor_tcea")
                }
            } footer: {
                VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                    Text(Cuotas24Text.prestamoEnds(Cuotas24Text.month(
                        PrestamoBancoLogic.ultimoVencimiento(datos, calendar: calendar))))
                    Text(Cuotas24Text.prestamoCreatesPayment)
                }
            }
        }
    }

    private func fila(_ titulo: String, _ valor: String, id: String) -> some View {
        AdaptiveRowStack {
            Text(titulo)
        } trailing: {
            Text(valor).monospacedDigit()
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(id)
    }

    // MARK: - Datos

    private var cuenta: Account? { viewModel.activeAccounts.first { $0.persistentModelID == cuentaID } }
    private var moneda: String { cuenta?.currencyCode ?? appPreferences.defaultCurrencyCode.rawValue }
    private func dinero(_ v: Double) -> String { appPreferences.currency(v, currencyCode: moneda, forceFullPrecision: true) }

    private var monto: Double { abs(AmountInputHelper.parseDecimal(montoTexto)) }
    private var tea: Double {
        guard !sinIntereses else { return 0 }
        let pct = AmountInputHelper.parseDecimal(teaTexto)
        return pct.isFinite && pct > 0 ? pct / 100 : 0
    }

    private var cuotaCalculada: Double? {
        monto > 0 ? CuotasCalculo.cuotaCalculada(monto: monto, tea: tea, cuotas: cuotas) : nil
    }

    /// Los datos del préstamo si están completos; la cuota pagada es la del banco si se escribió, si no la calculada.
    private var datos: PrestamoBancoLogic.Datos? {
        guard !nombre.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, cuenta != nil,
              let calculada = cuotaCalculada else { return nil }
        let delBanco = abs(AmountInputHelper.parseDecimal(cuotaBancoTexto))
        let pagada = delBanco > 0 && delBanco.isFinite ? delBanco : calculada
        return PrestamoBancoLogic.Datos(monto: monto, tea: tea, cuotas: cuotas,
                                        primerVencimiento: calendar.startOfDay(for: primerVencimiento),
                                        cuotaPagada: pagada)
    }

    private func cargar() {
        guard !cargado else { return }
        cargado = true
        viewModel.setContext(modelContext, deletionService: deletionService)
        guard let payment else {
            cuentaID = viewModel.activeAccounts.first?.persistentModelID
            return
        }
        nombre = payment.name
        cuentaID = payment.account?.persistentModelID
        subcategoria = payment.subcategory
        guard let d = PrestamoBancoLogic.datos(
            principal: payment.loanPrincipal, annualRate: payment.loanAnnualRate, count: payment.loanInstallmentCount,
            firstDue: payment.loanFirstDueDate, amount: payment.amount) else { return }
        let posix = Locale(identifier: "en_US_POSIX")
        montoTexto = String(format: "%.2f", locale: posix, d.monto)
        sinIntereses = d.tea == 0
        if d.tea > 0 { teaTexto = String(format: "%.2f", locale: posix, d.tea * 100) }
        cuotas = d.cuotas
        primerVencimiento = d.primerVencimiento
        pagadas = min(d.cuotas - 1, PrestamoBancoLogic.pagadas(d, nextDueDate: payment.nextDueDate, calendar: calendar))
        if PrestamoBancoLogic.esCuotaDelBanco(d) {
            cuotaBancoTexto = String(format: "%.2f", locale: posix, d.cuotaPagada)
        }
        calendarioAlAbrir = calendarioActual
    }

    private var calendarioActual: PrestamoBancoLogic.Calendario {
        PrestamoBancoLogic.Calendario(pagadas: pagadas, cuotas: cuotas, primerVencimiento: calendar.startOfDay(for: primerVencimiento))
    }

    private func guardar() {
        guard let datos, let cuenta else { return }
        let guardado = payment.map { payment in
            PrestamoBancoLogic.Guardado(
                proximo: payment.nextDueDate, activo: payment.isActive,
                pausado: ScheduledPaymentListLogic.isPaused(
                    isActive: payment.isActive, isRecurring: payment.isRecurring, lastPaidDate: payment.lastPaidDate,
                    nextDueDate: payment.nextDueDate, endDate: payment.endDate))
        }
        let (proximo, activo) = PrestamoBancoLogic.alGuardar(
            abierto: calendarioAlAbrir, actual: calendarioActual, guardado: guardado,
            calculado: PrestamoBancoLogic.proximoVencimiento(datos, pagadas: pagadas, calendar: calendar))
        let id = viewModel.savePayment(
            existing: payment,
            name: nombre.trimmingCharacters(in: .whitespacesAndNewlines),
            amount: datos.cuotaPagada,
            note: payment?.note ?? "",
            currencyCode: cuenta.currencyCode,
            transactionType: "expense",
            paymentCategory: .recurring,
            account: cuenta,
            subcategory: subcategoria,
            selectedTags: [],
            isRecurring: true,
            recurrenceType: .monthly,
            recurrenceInterval: 1,
            paymentDate: proximo,
            dayOfMonth: calendar.component(.day, from: datos.primerVencimiento),
            selectedWeekdays: [],
            yearlyMonth: nil,
            yearlyDay: nil,
            endDate: PrestamoBancoLogic.ultimoVencimiento(datos, calendar: calendar),
            notifyOnDueDate: payment?.notifyOnDueDate ?? true,
            notifyDaysBefore: payment?.notifyDaysBefore ?? 1,
            isActive: activo,
            loan: .some(datos)
        )
        if id != nil {
            DS.Haptic.success()
            onSaved()
            dismiss()
        } else {
            DS.Haptic.error()
            errorMessage = Cuotas24Text.editorSaveError
        }
    }

    private func borrar() {
        guard let payment else { return }
        if viewModel.deletePayment(payment) {
            DS.Haptic.warning()
            dismiss()
            onDelete()
        }
    }
}

