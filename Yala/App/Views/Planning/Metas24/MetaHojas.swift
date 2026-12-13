//
//  MetaHojas.swift
//  Yala
//
//  Las hojas de una meta (Metas 2.4, lote P06): Agregar y Retirar (mueven dinero entre «sin asignar» y la meta dentro
//  de la cuenta, sin registros), Usar (un gasto pagado desde la meta, que no cuenta en el presupuesto), «¿De qué meta
//  salen?» (`saldo_baja: A`) y el interés de una cuenta (TREA, depósito a plazo, interés proyectado y «Registrar
//  interés»).
//

import SwiftData
import SwiftUI

// MARK: - Agregar y Retirar

struct MetaMoverView: View {
    let tipo: MetasCalculo.Ajuste.Tipo
    let metaID: UUID?
    let cuentaID: UUID?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var appPreferences

    @State private var lectura: MetasServicio.Lectura?
    @State private var meta: UUID?
    @State private var cuenta: UUID?
    @State private var montoTexto = ""
    @State private var errorMessage: String?
    @State private var cargado = false

    private var agrega: Bool { tipo != .retirar }

    var body: some View {
        NavigationStack {
            Form {
                YalaFormSection {
                    Picker(Metas24Text.moveGoal, selection: $meta) {
                        ForEach(metasPosibles, id: \.id) { goal in
                            Text(goal.name).tag(Optional(goal.id))
                        }
                    }
                    .accessibilityIdentifier("metas_move_goal")
                    Picker(Metas24Text.moveAccount, selection: $cuenta) {
                        ForEach(cuentasPosibles, id: \.shortcutID) { account in
                            Text(account.name).tag(Optional(account.shortcutID))
                        }
                    }
                    .accessibilityIdentifier("metas_move_account")
                    TextField(Metas24Text.moveAmount, text: $montoTexto, prompt: Text(Metas24Text.moveAmount))
                        .amountKeyboard()
                        .accessibilityIdentifier("metas_move_amount")
                } footer: {
                    VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                        if let cuentaElegida {
                            Text(Metas24Text.moveAvailable(dinero(MetasCalculo.importe(tope), cuentaElegida.currencyCode)))
                                .foregroundStyle(excede ? Color.hotPink : Color(uiColor: .secondaryLabel))
                                .accessibilityIdentifier("metas_move_available")
                        }
                        Text(agrega ? Metas24Text.moveAddFooter : Metas24Text.moveWithdrawFooter)
                    }
                }
                if let errorMessage {
                    YalaFormSection { Text(errorMessage).foregroundStyle(Color.hotPink).font(DS.Typography.caption) }
                }
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .yalaScreenBackground(.subtle)
            .navigationTitle(agrega ? Metas24Text.moveAddTitle : Metas24Text.moveWithdrawTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "xmark", label: L10n.Action.cancel) { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    YalaSaveButton(action: guardar, isDisabled: !puedeGuardar,
                                   disabledHint: excede ? Metas24Text.moveTooMuch : Metas24Text.moveAmount,
                                   accessibilityID: "metas_move_save")
                }
            }
            .onAppear(perform: cargar)
            .onChange(of: meta) { _, _ in ajustarCuenta() }
        }
    }

    // MARK: - Datos

    private var metasPosibles: [SavingsGoal] {
        guard let lectura else { return [] }
        let filas = Set(lectura.foto.filas.filter { !$0.cumplida || !agrega }.map(\.id))
        return lectura.metas.filter { goal in
            filas.contains(goal.id) && (cuentaID == nil || goal.accountIDs.contains(cuentaID ?? UUID()))
        }
    }

    private var cuentasPosibles: [Account] {
        guard let lectura, let meta, let goal = lectura.meta(meta) else { return [] }
        return goal.accountIDs.compactMap { lectura.cuenta($0) }
    }

    private var cuentaElegida: Account? { cuenta.flatMap { lectura?.cuenta($0) } }

    /// Agregar: lo sin asignar de la cuenta. Retirar: lo que la meta tiene ahí.
    private var tope: Int64 {
        guard let lectura, let cuenta else { return 0 }
        if agrega { return max(0, lectura.foto.sinAsignar[cuenta] ?? 0) }
        guard let meta else { return 0 }
        return max(0, lectura.foto.estado.apartado(meta: meta, cuenta: cuenta))
    }

    private var monto: Double { AmountInputHelper.parseDecimal(montoTexto) }
    private var excede: Bool { MetasCalculo.cents(monto) > tope }
    private var puedeGuardar: Bool { meta != nil && cuenta != nil && MetasCalculo.cents(monto) > 0 && !excede }

    private func dinero(_ valor: Double, _ divisa: String) -> String {
        appPreferences.currency(valor, currencyCode: divisa, forceFullPrecision: true)
    }

    private func ajustarCuenta() {
        let posibles = cuentasPosibles.map(\.shortcutID)
        if let cuenta, posibles.contains(cuenta) { return }
        cuenta = posibles.first
    }

    private func cargar() {
        guard !cargado else { return }
        cargado = true
        lectura = MetasServicio.leer(context: modelContext)
        meta = metaID ?? metasPosibles.first?.id
        cuenta = cuentaID
        ajustarCuenta()
    }

    private func guardar() {
        guard puedeGuardar, let lectura, let meta, let cuenta, let goal = lectura.meta(meta) else { return }
        let centimos = MetasCalculo.cents(monto)
        let firmado = MetasCalculo.importe(agrega ? centimos : -centimos)
        if MetasServicio.mover(goal, tipo: agrega ? .agregar : .retirar, cuenta: cuenta, monto: firmado,
                               context: modelContext) {
            DS.Haptic.success()
            dismiss()
        } else {
            DS.Haptic.error()
            errorMessage = Metas24Text.saveError
        }
    }
}

// MARK: - Usar

struct MetaUsarView: View {
    let metaID: UUID

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var appPreferences

    @State private var lectura: MetasServicio.Lectura?
    @State private var cuenta: UUID?
    @State private var montoTexto = ""
    @State private var descripcion = ""
    @State private var subcategoria: Subcategory?
    @State private var fecha = Date.now
    @State private var showsCategorias = false
    @State private var errorMessage: String?
    @State private var cargado = false

    var body: some View {
        NavigationStack {
            Form {
                YalaFormSection {
                    TextField(Metas24Text.moveAmount, text: $montoTexto, prompt: Text(Metas24Text.moveAmount))
                        .amountKeyboard()
                        .accessibilityIdentifier("metas_use_amount")
                    TextField(Metas24Text.useDescription, text: $descripcion,
                              prompt: Text(Metas24Text.useDescriptionPlaceholder))
                        .accessibilityIdentifier("metas_use_description")
                    Picker(Metas24Text.moveAccount, selection: $cuenta) {
                        ForEach(cuentasConDinero, id: \.shortcutID) { account in
                            Text(account.name).tag(Optional(account.shortcutID))
                        }
                    }
                    .accessibilityIdentifier("metas_use_account")
                    Button {
                        showsCategorias = true
                    } label: {
                        HStack {
                            Text(Metas24Text.useCategory).foregroundStyle(.primary)
                            Spacer()
                            Text(subcategoria?.name ?? Metas24Text.useChooseCategory)
                                .foregroundStyle(Color(uiColor: .secondaryLabel))
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("metas_use_category")
                    DatePicker(Metas24Text.useDate, selection: $fecha, in: ...Date.now, displayedComponents: .date)
                } footer: {
                    VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                        if let cuentaElegida {
                            Text(Metas24Text.moveAvailable(
                                appPreferences.currency(MetasCalculo.importe(tope), currencyCode: cuentaElegida.currencyCode,
                                                        forceFullPrecision: true)))
                                .foregroundStyle(excede ? Color.hotPink : Color(uiColor: .secondaryLabel))
                        }
                        Text(Metas24Text.useFooter)
                    }
                }
                if let errorMessage {
                    YalaFormSection { Text(errorMessage).foregroundStyle(Color.hotPink).font(DS.Typography.caption) }
                }
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .yalaScreenBackground(.subtle)
            .navigationTitle(Metas24Text.useTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "xmark", label: L10n.Action.cancel) { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    YalaSaveButton(action: guardar, isDisabled: !puedeGuardar,
                                   disabledHint: excede ? Metas24Text.moveTooMuch : Metas24Text.moveAmount,
                                   accessibilityID: "metas_use_save")
                }
            }
            .sheet(isPresented: $showsCategorias) {
                SubcategorySelectorSheet(selectedSubcategory: $subcategoria, transactionType: .expense)
            }
            .onAppear(perform: cargar)
        }
    }

    private var cuentasConDinero: [Account] {
        guard let lectura, let goal = lectura.meta(metaID) else { return [] }
        return goal.accountIDs.compactMap { id in
            lectura.foto.estado.apartado(meta: metaID, cuenta: id) > 0 ? lectura.cuenta(id) : nil
        }
    }

    private var cuentaElegida: Account? { cuenta.flatMap { lectura?.cuenta($0) } }

    private var tope: Int64 {
        guard let lectura, let cuenta else { return 0 }
        return max(0, lectura.foto.estado.apartado(meta: metaID, cuenta: cuenta))
    }

    private var monto: Double { AmountInputHelper.parseDecimal(montoTexto) }
    private var excede: Bool { MetasCalculo.cents(monto) > tope }
    private var puedeGuardar: Bool { cuenta != nil && MetasCalculo.cents(monto) > 0 && !excede }

    private func cargar() {
        guard !cargado else { return }
        cargado = true
        lectura = MetasServicio.leer(context: modelContext)
        cuenta = cuentasConDinero.first?.shortcutID
    }

    private func guardar() {
        guard puedeGuardar, let lectura, let goal = lectura.meta(metaID), let cuentaElegida else { return }
        let nota = descripcion.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? goal.name : descripcion
        if MetasServicio.usar(goal, monto: monto, cuenta: cuentaElegida, subcategoria: subcategoria, nota: nota,
                              fecha: fecha, context: modelContext) != nil {
            DS.Haptic.success()
            dismiss()
        } else {
            DS.Haptic.error()
            errorMessage = Metas24Text.saveError
        }
    }
}

// MARK: - ¿De qué meta salen?

struct MetaBajaView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var appPreferences

    @State private var lectura: MetasServicio.Lectura?
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                if let lectura, let baja = lectura.foto.baja, let cuenta = lectura.cuenta(baja.cuenta) {
                    YalaFormSection {
                        ForEach(baja.metas, id: \.self) { id in
                            if let goal = lectura.meta(id) {
                                Button { responder(goal, baja: baja, lectura: lectura) } label: {
                                    AdaptiveRowStack {
                                        Text(goal.name).foregroundStyle(.primary)
                                    } trailing: {
                                        Text(Metas24Text.dropHas(dinero(
                                            lectura.foto.estado.apartado(meta: id, cuenta: baja.cuenta),
                                            cuenta.currencyCode)))
                                            .font(DS.Typography.captionSmall)
                                            .foregroundStyle(Color(uiColor: .secondaryLabel))
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("metas_drop_goal")
                            }
                        }
                    } header: {
                        Text(Metas24Text.dropTitle(dinero(baja.faltan, cuenta.currencyCode)))
                    } footer: {
                        Text(Metas24Text.dropFooter)
                    }
                } else if lectura != nil {
                    YalaFormSection { Text(Metas24Text.dropDone) }
                }
                if let errorMessage {
                    YalaFormSection { Text(errorMessage).foregroundStyle(Color.hotPink).font(DS.Typography.caption) }
                }
            }
            .scrollContentBackground(.hidden)
            .yalaScreenBackground(.subtle)
            .navigationTitle(Metas24Text.dropAction)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "xmark", label: L10n.Action.cancel) { dismiss() }
                }
            }
            .onAppear { lectura = MetasServicio.leer(context: modelContext) }
        }
    }

    private func dinero(_ centimos: Int64, _ divisa: String) -> String {
        appPreferences.currency(MetasCalculo.importe(centimos), currencyCode: divisa, forceFullPrecision: true)
    }

    /// Descuenta de la meta elegida. Si aún falta (la meta tenía menos), la hoja se queda con lo que queda.
    private func responder(_ goal: SavingsGoal, baja: MetasCalculo.Baja, lectura: MetasServicio.Lectura) {
        guard MetasServicio.responderBaja(goal, baja: baja, estado: lectura.foto.estado, context: modelContext) else {
            DS.Haptic.error()
            errorMessage = Metas24Text.saveError
            return
        }
        DS.Haptic.success()
        let nueva = MetasServicio.leer(context: modelContext)
        if nueva.foto.baja == nil { dismiss() } else { self.lectura = nueva }
    }
}

// MARK: - El interés de una cuenta

struct CuentaInteresView: View {
    let cuentaID: UUID

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var appPreferences

    @State private var lectura: MetasServicio.Lectura?
    @State private var treaTexto = ""
    @State private var esPlazo = false
    @State private var vence = Calendar.current.date(byAdding: .month, value: 6, to: .now) ?? .now
    @State private var interesTexto = ""
    @State private var errorMessage: String?
    @State private var cargado = false

    var body: some View {
        NavigationStack {
            Form {
                YalaFormSection {
                    TextField(Metas24Text.interestRate, text: $treaTexto, prompt: Text(Metas24Text.interestRate))
                        .amountKeyboard()
                        .accessibilityIdentifier("metas_interest_rate")
                    Toggle(Metas24Text.interestHasMaturity, isOn: $esPlazo)
                        .accessibilityIdentifier("metas_interest_term")
                    if esPlazo {
                        DatePicker(Metas24Text.interestMaturity, selection: $vence, in: Date.now...,
                                   displayedComponents: .date)
                    }
                } footer: {
                    VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                        if let cuenta, trea > 0 {
                            Text(Metas24Text.interestProjected(dinero(
                                MetasCalculo.interesDelMes(saldo: saldo, trea: trea), cuenta.currencyCode)))
                                .accessibilityIdentifier("metas_interest_projected")
                            if esPlazo {
                                Text(Metas24Text.interestToMaturity(
                                    dinero(MetasCalculo.interesHastaVencer(
                                        saldo: saldo, trea: trea, desde: .now, vence: vence, calendar: .current),
                                           cuenta.currencyCode),
                                    Metas24Text.day(vence)))
                            }
                        }
                        Text(Metas24Text.interestFooter)
                    }
                }
                YalaFormSection {
                    TextField(Metas24Text.interestAmount, text: $interesTexto, prompt: Text(Metas24Text.interestAmount))
                        .amountKeyboard()
                        .accessibilityIdentifier("metas_interest_amount")
                    Button(Metas24Text.interestRegister, action: registrar)
                        .disabled(MetasCalculo.cents(AmountInputHelper.parseDecimal(interesTexto)) <= 0)
                        .accessibilityIdentifier("metas_interest_register")
                } header: {
                    Text(Metas24Text.interestRegister)
                } footer: {
                    Text(Metas24Text.interestRegisterFooter)
                }
                if let errorMessage {
                    YalaFormSection { Text(errorMessage).foregroundStyle(Color.hotPink).font(DS.Typography.caption) }
                }
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .yalaScreenBackground(.subtle)
            .navigationTitle(cuenta?.name ?? Metas24Text.interestTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "xmark", label: L10n.Action.cancel) { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    YalaSaveButton(action: guardarTasa, isDisabled: cuenta == nil, disabledHint: nil,
                                   accessibilityID: "metas_interest_save")
                }
            }
            .onAppear(perform: cargar)
        }
    }

    private var cuenta: Account? { lectura?.cuenta(cuentaID) }
    private var saldo: Int64 { lectura?.foto.saldos[cuentaID] ?? 0 }

    /// La TREA como fracción (lo que se escribe en %).
    private var trea: Double {
        let valor = AmountInputHelper.parseDecimal(treaTexto)
        return valor.isFinite && valor > 0 ? valor / 100 : 0
    }

    private func dinero(_ centimos: Int64, _ divisa: String) -> String {
        appPreferences.currency(MetasCalculo.importe(centimos), currencyCode: divisa, forceFullPrecision: true)
    }

    private func cargar() {
        guard !cargado else { return }
        cargado = true
        lectura = MetasServicio.leer(context: modelContext)
        guard let cuenta else { return }
        if let rate = cuenta.annualYieldRate, rate > 0 {
            treaTexto = Metas24Text.percentNumber(rate)
        }
        if let date = cuenta.termDepositMaturity {
            esPlazo = true
            vence = date
        }
    }

    private func guardarTasa() {
        guard let cuenta else { return }
        cuenta.annualYieldRate = trea > 0 ? trea : nil
        cuenta.termDepositMaturity = esPlazo ? vence : nil
        do {
            try modelContext.save()
            SessionState.shared.incrementDataVersion()
            DS.Haptic.success()
            dismiss()
        } catch {
            #if DEBUG
            print("CuentaInteresView: Error: \(error)")
            #endif
            modelContext.rollback()
            DS.Haptic.error()
            errorMessage = Metas24Text.saveError
        }
    }

    private func registrar() {
        guard let lectura, let cuenta else { return }
        let monto = AmountInputHelper.parseDecimal(interesTexto)
        if MetasServicio.registrarInteres(
            monto: monto, cuenta: cuenta, metas: lectura.metas, foto: lectura.foto, subcategoria: nil,
            nota: Metas24Text.interestNote, context: modelContext) != nil {
            DS.Haptic.success()
            interesTexto = ""
            self.lectura = MetasServicio.leer(context: modelContext)
        } else {
            DS.Haptic.error()
            errorMessage = Metas24Text.saveError
        }
    }
}
