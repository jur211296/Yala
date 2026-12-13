//
//  MetaEditorView.swift
//  Yala
//
//  Nueva meta y editar meta (Metas 2.4, lote P06): nombre, objetivo, fecha opcional, las cuentas que la llenan, lo que
//  aparta para empezar de lo que ya hay en cada una (`metas_base: A`) y el monto fijo que recibe de lo que entra
//  (`reparto: A`). Al editar no se vuelve a apartar el inicial: para mover dinero están Agregar y Retirar.
//

import SwiftData
import SwiftUI

struct MetaEditorView: View {
    let goalID: UUID?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var appPreferences

    @State private var lectura: MetasServicio.Lectura?
    @State private var nombre = ""
    @State private var objetivoTexto = ""
    @State private var conFecha = false
    @State private var fecha = Calendar.current.date(byAdding: .month, value: 12, to: .now) ?? .now
    @State private var cuentasElegidas: [UUID] = []
    @State private var iniciales: [Inicial] = []
    @State private var mensualTexto = ""
    @State private var errorMessage: String?
    @State private var cargado = false

    private var esNueva: Bool { goalID == nil }

    var body: some View {
        NavigationStack {
            Form {
                metaSection
                cuentasSection
                if esNueva, !cuentasElegidas.isEmpty { inicialSection }
                mensualSection
                if let errorMessage {
                    YalaFormSection { Text(errorMessage).foregroundStyle(Color.hotPink).font(DS.Typography.caption) }
                }
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .yalaScreenBackground(.subtle)
            .navigationTitle(esNueva ? Metas24Text.editorNewTitle : Metas24Text.editorEditTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "xmark", label: L10n.Action.cancel) { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    YalaSaveButton(action: guardar, isDisabled: !puedeGuardar,
                                   disabledHint: inicialExcedido ? Metas24Text.editorTooMuch : Metas24Text.editorMissing,
                                   accessibilityID: "metas_editor_save")
                }
            }
            .onAppear(perform: cargar)
        }
    }

    // MARK: - Secciones

    private var metaSection: some View {
        YalaFormSection {
            TextField(Metas24Text.editorName, text: $nombre, prompt: Text(Metas24Text.editorNamePlaceholder))
                .accessibilityIdentifier("metas_editor_name")
            TextField(Metas24Text.editorTarget, text: $objetivoTexto, prompt: Text(Metas24Text.editorTarget))
                .amountKeyboard()
                .accessibilityIdentifier("metas_editor_target")
            Toggle(Metas24Text.editorHasDate, isOn: $conFecha)
                .accessibilityIdentifier("metas_editor_has_date")
            if conFecha {
                DatePicker(Metas24Text.editorDate, selection: $fecha, in: Date.now..., displayedComponents: .date)
                    .accessibilityIdentifier("metas_editor_date")
            }
        }
    }

    private var cuentasSection: some View {
        YalaFormSection {
            ForEach(lectura?.cuentas ?? [], id: \.shortcutID) { cuenta in
                Button { alternar(cuenta.shortcutID) } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                            Text(cuenta.name).foregroundStyle(.primary)
                            Text(cuenta.currencyCode).font(DS.Typography.captionSmall)
                                .foregroundStyle(Color(uiColor: .secondaryLabel))
                        }
                        Spacer()
                        if cuentasElegidas.contains(cuenta.shortcutID) {
                            Image(systemName: "checkmark").foregroundStyle(.tint)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(cuentasElegidas.contains(cuenta.shortcutID) ? .isSelected : [])
                .accessibilityIdentifier("metas_editor_account")
            }
        } header: {
            Text(Metas24Text.editorAccounts)
        } footer: {
            Text(Metas24Text.editorAccountsFooter)
        }
    }

    private var inicialSection: some View {
        YalaFormSection {
            ForEach($iniciales) { $item in
                let id = item.id
                if let cuenta = lectura?.cuenta(id) {
                    VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                        TextField(Metas24Text.editorFrom(cuenta.name), text: $item.texto,
                                  prompt: Text(Metas24Text.editorFrom(cuenta.name)))
                            .amountKeyboard()
                            .accessibilityIdentifier("metas_editor_initial")
                        Text(Metas24Text.moveAvailable(dinero(MetasCalculo.importe(libre(id)), cuenta.currencyCode)))
                            .font(DS.Typography.captionSmall)
                            .foregroundStyle(excede(id) ? Color.hotPink : Color(uiColor: .secondaryLabel))
                    }
                }
            }
        } header: {
            Text(Metas24Text.editorStart)
        } footer: {
            if inicialTotal > 0 {
                Text(Metas24Text.editorStartsAt(dinero(inicialTotal, divisa)))
            }
        }
    }

    private var mensualSection: some View {
        YalaFormSection {
            TextField(Metas24Text.editorMonthly, text: $mensualTexto, prompt: Text(Metas24Text.editorMonthly))
                .amountKeyboard()
                .accessibilityIdentifier("metas_editor_monthly")
        } header: {
            Text(Metas24Text.editorMonthly)
        } footer: {
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                if let necesita = necesitaAlMes {
                    Text(Metas24Text.editorNeeds(dinero(necesita, divisa), Metas24Text.longMonth(fecha)))
                        .accessibilityIdentifier("metas_editor_needs")
                }
                Text(Metas24Text.editorMonthlyFooter)
            }
        }
    }

    // MARK: - Datos

    /// La divisa de la meta: la que ya tiene, o la de la primera cuenta elegida.
    private var divisa: String {
        if let goalID, let goal = lectura?.meta(goalID) { return goal.currencyCode }
        if let primera = cuentasElegidas.first, let cuenta = lectura?.cuenta(primera) { return cuenta.currencyCode }
        return appPreferences.defaultCurrencyCode.rawValue
    }

    private var objetivo: Double { AmountInputHelper.parseDecimal(objetivoTexto) }
    private var mensual: Double { AmountInputHelper.parseDecimal(mensualTexto) }

    private func inicial(_ id: UUID) -> Double { AmountInputHelper.parseDecimal(iniciales.first { $0.id == id }?.texto ?? "") }
    private func libre(_ id: UUID) -> Int64 { max(0, lectura?.foto.sinAsignar[id] ?? lectura?.foto.saldos[id] ?? 0) }
    private func excede(_ id: UUID) -> Bool { MetasCalculo.cents(inicial(id)) > libre(id) }

    private var inicialExcedido: Bool { esNueva && cuentasElegidas.contains(where: excede) }

    /// Lo que aparta al empezar, en la divisa de la meta (las cuentas en otra divisa, convertidas).
    private var inicialTotal: Double {
        guard let lectura else { return 0 }
        let converter = CurrencyConverter.shared
        return cuentasElegidas.reduce(0) { suma, id in
            guard let cuenta = lectura.cuenta(id) else { return suma }
            let valor = inicial(id)
            guard valor > 0 else { return suma }
            if cuenta.currencyCode == divisa { return suma + valor }
            let convertido = converter.convertWithLatestRate(Decimal(valor), from: cuenta.currencyCode, to: divisa)
            return suma + NSDecimalNumber(decimal: convertido).doubleValue
        }
    }

    /// «Te faltan S/ 450 al mes para septiembre de 2027»: solo con fecha y si el monto del mes no alcanza.
    private var necesitaAlMes: Double? {
        guard conFecha, objetivo > 0 else { return nil }
        let actual: Int64
        if let goalID, let fila = lectura?.foto.filas.first(where: { $0.id == goalID }) {
            actual = MetasCalculo.cents(fila.actual)
        } else {
            actual = MetasCalculo.cents(inicialTotal)
        }
        let necesita = MetasCalculo.necesitasAlMes(
            actual: actual, objetivo: MetasCalculo.cents(objetivo), fecha: fecha, hoy: .now, calendar: .current)
        guard necesita > MetasCalculo.cents(mensual) else { return nil }
        return MetasCalculo.importe(necesita)
    }

    private var puedeGuardar: Bool {
        !nombre.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && objetivo > 0 && !cuentasElegidas.isEmpty
            && !inicialExcedido
    }

    private func dinero(_ valor: Double, _ divisa: String) -> String {
        appPreferences.currency(valor, currencyCode: divisa, forceFullPrecision: true)
    }

    private func alternar(_ id: UUID) {
        if let indice = cuentasElegidas.firstIndex(of: id) {
            cuentasElegidas.remove(at: indice)
            iniciales.removeAll { $0.id == id }
        } else {
            cuentasElegidas.append(id)
            iniciales.append(Inicial(id: id))
        }
        DS.Haptic.selection()
    }

    private func cargar() {
        guard !cargado else { return }
        cargado = true
        let leida = MetasServicio.leer(context: modelContext, todasLasCuentas: true)
        lectura = leida
        guard let goalID, let goal = leida.meta(goalID) else { return }
        nombre = goal.name
        objetivoTexto = AmountInputHelper.formatWithGrouping(goal.targetAmount)
        conFecha = goal.targetDate != nil
        if let date = goal.targetDate { fecha = date }
        cuentasElegidas = goal.accountIDs
        mensualTexto = goal.monthlyAmount > 0 ? AmountInputHelper.formatWithGrouping(goal.monthlyAmount) : ""
    }

    private func guardar() {
        guard puedeGuardar, let lectura else { return }
        let ok: Bool
        if let goalID, let goal = lectura.meta(goalID) {
            ok = MetasServicio.actualizar(
                goal, nombre: nombre, objetivo: objetivo, fecha: conFecha ? fecha : nil, mensual: mensual,
                cuentas: cuentasElegidas, context: modelContext)
        } else {
            let cuentas = cuentasElegidas.compactMap { lectura.cuenta($0) }
            let inicial = Dictionary(uniqueKeysWithValues: cuentasElegidas.map { ($0, inicial($0)) })
            ok = MetasServicio.crear(
                nombre: nombre, objetivo: objetivo, fecha: conFecha ? fecha : nil, mensual: mensual, cuentas: cuentas,
                inicial: inicial, context: modelContext) != nil
        }
        if ok {
            DS.Haptic.success()
            dismiss()
        } else {
            DS.Haptic.error()
            errorMessage = Metas24Text.saveError
        }
    }
}

/// Lo que se aparta de una cuenta al crear la meta, tal como se escribe.
private struct Inicial: Identifiable {
    let id: UUID
    var texto = ""
}
