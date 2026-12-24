//
//  SaldoInicialEnCuotasView.swift
//  Yala
//
//  «Pasar a cuotas una parte» del saldo inicial de una tarjeta (card YAL-399): monto, cuotas que quedan, monto de cada
//  cuota (calculado y editable) y próxima cuota, con «Así queda» debajo. El mismo formulario cambia una parte ya pasada
//  y la devuelve al saldo inicial. Se abre desde el detalle del registro «Saldo inicial» (o de la parte) y desde el
//  detalle de la parte en Planificación › Cuotas.
//

import SwiftData
import SwiftUI

struct SaldoInicialEnCuotasView: View {
    enum Modo {
        /// Desde el saldo inicial: crea una parte nueva.
        case nueva(TransactionItem)
        /// Una parte ya pasada: se cambia o se devuelve.
        case editar(TransactionItem)
    }

    let modo: Modo
    /// «Devolver al saldo inicial» borra la parte. Solo se ofrece donde quien presenta el formulario no vuelve a leerla
    /// después (el detalle de Cuotas); el detalle de Registros la seguiría pintando ya borrada.
    var permiteDevolver = true
    var onSaved: () -> Void = {}

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var montoTexto = ""
    @State private var cuotaTexto = ""
    @State private var cuotas = 6
    @State private var proxima = Date.now
    @State private var cargado = false
    @State private var preguntaDevolver = false
    @State private var errorAlGuardar = false
    /// El «hoy» del formulario, fijo al abrirlo.
    @State private var hoy = Date.now

    @FocusState private var campo: Campo?
    private enum Campo { case monto, cuota }

    private var calendar: Calendar { .current }

    var body: some View {
        // Tras devolver, la parte está borrada mientras la hoja se cierra: no se lee nada de ella.
        if itemBorrado {
            Color.clear
        } else {
            formulario
        }
    }

    private var itemBorrado: Bool {
        switch modo {
        case .nueva(let item), .editar(let item): return item.isDeleted || item.modelContext == nil
        }
    }

    private var formulario: some View {
        NavigationStack {
            Form {
                introSection
                cuantoSection
                cuotasSection
                asiQuedaSection
                if case .editar = modo, permiteDevolver {
                    YalaFormSection {
                        Button(SaldoInicialCuotasText.devolver, role: .destructive) { preguntaDevolver = true }
                            .accessibilityIdentifier("saldo_cuotas_undo")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .yalaScreenBackground(.subtle)
            .navigationTitle(titulo)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "xmark", label: L10n.Action.cancel) { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    YalaSaveButton(action: guardar, isDisabled: problema != nil,
                                   disabledHint: problemaTexto ?? SaldoInicialCuotasText.faltaMonto,
                                   accessibilityID: "saldo_cuotas_save")
                }
                // El teclado numérico no tiene Intro y tapa «Así queda»: «Listo» lo baja (molde de Dividir boleta).
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    YalaToolbarTextButton(L10n.Action.done) { campo = nil }
                        .accessibilityIdentifier("saldo_cuotas_keyboard_done")
                }
            }
            .alert(SaldoInicialCuotasText.devolverTitulo, isPresented: $preguntaDevolver) {
                Button(SaldoInicialCuotasText.devolver, role: .destructive, action: devolver)
                Button(L10n.Action.cancel, role: .cancel) {}
            } message: {
                Text(SaldoInicialCuotasText.devolverMensaje)
            }
            .alert(L10n.Common.error, isPresented: $errorAlGuardar) {
                Button(L10n.Common.ok, role: .cancel) {}
            }
            .onAppear(perform: cargar)
        }
    }

    private var titulo: String {
        if case .editar = modo { return SaldoInicialCuotasText.tituloEditar }
        return SaldoInicialCuotasText.tituloNuevo
    }

    // MARK: - Secciones

    @ViewBuilder
    private var introSection: some View {
        if case .nueva(let saldo) = modo {
            YalaFormSection {
                Text(SaldoInicialCuotasText.intro(dinero(abs(saldo.amount))))
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("saldo_cuotas_intro")
            }
        }
    }

    private var cuantoSection: some View {
        YalaFormSection {
            TextField(SaldoInicialCuotasText.monto, text: $montoTexto, prompt: Text(SaldoInicialCuotasText.monto))
                .amountKeyboard()
                .focused($campo, equals: .monto)
                .accessibilityLabel(SaldoInicialCuotasText.monto)
                .accessibilityIdentifier("saldo_cuotas_amount")
                .onChange(of: montoTexto) { _, _ in montoCambio() }
        } header: {
            Text(SaldoInicialCuotasText.cuantoHeader)
        } footer: {
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                Text(SaldoInicialCuotasText.montoPie(dinero(disponible)))
                if let problemaTexto, case .pasaDelSaldo = problema {
                    Text(problemaTexto)
                        .foregroundStyle(Color.hotPink)
                        .accessibilityIdentifier("saldo_cuotas_error")
                }
            }
        }
    }

    private var cuotasSection: some View {
        YalaFormSection {
            Stepper(value: $cuotas, in: SaldoInicialEnCuotasLogic.cuotasRange) {
                AdaptiveRowStack {
                    Text(SaldoInicialCuotasText.cuotasQueQuedan)
                } trailing: {
                    Text(verbatim: "\(cuotas)").monospacedDigit()
                }
            }
            .accessibilityValue(Text(verbatim: "\(cuotas)"))
            .accessibilityIdentifier("saldo_cuotas_count")
            .onChange(of: cuotas) { _, _ in cuotasCambio() }

            AdaptiveRowStack {
                Text(SaldoInicialCuotasText.cuota)
            } trailing: {
                TextField(SaldoInicialCuotasText.cuota, text: $cuotaTexto, prompt: Text(verbatim: "0.00"))
                    .amountKeyboard()
                    .multilineTextAlignment(.trailing)
                    .monospacedDigit()
                    .focused($campo, equals: .cuota)
                    .accessibilityLabel(SaldoInicialCuotasText.cuota)
                    .accessibilityIdentifier("saldo_cuotas_installment")
                    .onChange(of: cuotaTexto) { _, _ in cuotaCambio() }
            }

            proximaFila
        } footer: {
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                Text(SaldoInicialCuotasText.cuotaPie)
                Text(SaldoInicialCuotasText.proximaPie(
                    Cuotas24Text.day(proxima),
                    Cuotas24Text.day(SaldoInicialEnCuotasLogic.ultimaCuota(proxima: proxima, cuotas: cuotas,
                                                                          calendar: calendar))))
                    .accessibilityIdentifier("saldo_cuotas_next_footer")
                if opcionesDeProxima.isEmpty {
                    Text(SaldoInicialCuotasText.proximaSinFechas)
                }
            }
        }
    }

    @ViewBuilder
    private var proximaFila: some View {
        if opcionesDeProxima.isEmpty {
            DatePicker(SaldoInicialCuotasText.proxima, selection: $proxima, displayedComponents: .date)
                .accessibilityIdentifier("saldo_cuotas_next")
        } else {
            Picker(SaldoInicialCuotasText.proxima, selection: $proxima) {
                ForEach(opcionesDeProxima, id: \.self) { fecha in
                    Text(Cuotas24Text.day(fecha)).tag(fecha)
                }
            }
            .accessibilityIdentifier("saldo_cuotas_next")
        }
    }

    @ViewBuilder
    private var asiQuedaSection: some View {
        let reparto = repartoActual
        YalaFormSection {
            fila(SaldoInicialCuotasText.asiQuedaSaldoInicial, reparto.saldoInicial, id: "saldo_cuotas_result_initial")
            fila(SaldoInicialCuotasText.asiQuedaEnCuotas, reparto.enCuotas, id: "saldo_cuotas_result_installments")
            fila(SaldoInicialCuotasText.asiQuedaDebes, reparto.debes, id: "saldo_cuotas_result_total")
        } header: {
            Text(SaldoInicialCuotasText.asiQuedaHeader)
        } footer: {
            Text(SaldoInicialCuotasText.asiQuedaPie)
        }
    }

    private func fila(_ titulo: String, _ valor: Double, id: String) -> some View {
        AdaptiveRowStack {
            Text(titulo)
        } trailing: {
            Text(dinero(valor)).monospacedDigit()
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(id)
    }

    // MARK: - Datos

    private var parteActual: TransactionItem? {
        if case .editar(let parte) = modo { return parte }
        return nil
    }

    private var saldoInicial: TransactionItem? {
        switch modo {
        case .nueva(let saldo): return saldo
        case .editar(let parte): return SaldoInicialEnCuotasService.saldoInicial(de: parte.account)
        }
    }

    private var tarjeta: Account? {
        switch modo {
        case .nueva(let item), .editar(let item): return item.account
        }
    }

    private var moneda: String {
        switch modo {
        case .nueva(let item), .editar(let item): return item.currencyCode
        }
    }

    private func dinero(_ valor: Double) -> String {
        appPreferences.currency(valor, currencyCode: moneda, forceFullPrecision: true)
    }

    private var monto: Double { abs(AmountInputHelper.parseDecimal(montoTexto)) }

    private var disponible: Double {
        SaldoInicialEnCuotasLogic.disponible(saldoInicial: saldoInicial?.amount ?? 0,
                                             parteActual: parteActual?.amount ?? 0)
    }

    private var problema: SaldoInicialEnCuotasLogic.Problema? {
        SaldoInicialEnCuotasLogic.problema(monto: monto, cuotas: cuotas, disponible: disponible)
    }

    private var problemaTexto: String? {
        switch problema {
        case .none: return nil
        case .sinMonto, .cuotasFueraDeRango: return SaldoInicialCuotasText.faltaMonto
        case .pasaDelSaldo(let tope): return SaldoInicialCuotasText.pasaDelSaldo(dinero(tope))
        }
    }

    /// Lo que se ve en «Así queda», en positivo (deuda): saldo inicial, en cuotas (todas las partes) y lo que debes.
    private var repartoActual: (saldoInicial: Double, enCuotas: Double, debes: Double) {
        let otras = SaldoInicialEnCuotasService.partes(de: tarjeta)
            .filter { $0.persistentModelID != parteActual?.persistentModelID }
            .reduce(0.0) { $0 + abs($1.amount) }
        let usado = problema == nil || problema == .cuotasFueraDeRango ? monto : 0
        let reparto = SaldoInicialEnCuotasLogic.reparto(saldoInicial: saldoInicial?.amount ?? 0,
                                                        parteActual: parteActual?.amount ?? 0, monto: usado)
        let inicial = -reparto.saldoInicial
        let enCuotas = otras + abs(reparto.parte)
        return (inicial, enCuotas, inicial + enCuotas)
    }

    private var opcionesDeProxima: [Date] {
        var opciones = SaldoInicialEnCuotasLogic.proximasCuotas(
            statementDay: tarjeta?.creditCardStatementDay, paymentDay: tarjeta?.creditCardPaymentDay, hoy: hoy,
            calendar: calendar)
        // Al editar, la fecha guardada se ofrece aunque ya pasó: guardar sin tocarla no la mueve.
        if !opciones.isEmpty, let guardada = parteActual?.installmentFirstDueDate,
           !opciones.contains(calendar.startOfDay(for: guardada)) {
            opciones.append(calendar.startOfDay(for: guardada))
            opciones.sort()
        }
        return opciones
    }

    // MARK: - Monto y cuota enlazados

    /// Escribir el monto recalcula la cuota; escribir la cuota recalcula el monto. Solo reacciona al campo con el foco,
    /// para que la escritura del otro no rebote.
    private func montoCambio() {
        guard cargado, campo == .monto else { return }
        cuotaTexto = textoDe(SaldoInicialEnCuotasLogic.cuota(monto: monto, cuotas: cuotas))
    }

    private func cuotaCambio() {
        guard cargado, campo == .cuota else { return }
        let cuota = abs(AmountInputHelper.parseDecimal(cuotaTexto))
        montoTexto = textoDe(SaldoInicialEnCuotasLogic.monto(cuota: cuota, cuotas: cuotas))
    }

    /// Cambiar las cuotas recalcula la cuota sobre el mismo monto.
    private func cuotasCambio() {
        guard cargado else { return }
        cuotaTexto = textoDe(SaldoInicialEnCuotasLogic.cuota(monto: monto, cuotas: cuotas))
    }

    private func textoDe(_ valor: Double) -> String {
        guard valor > 0 else { return "" }
        return AmountInputHelper.formatWithGrouping(valor)
    }

    // MARK: - Cargar, guardar, devolver

    private func cargar() {
        guard !cargado else { return }
        hoy = .now
        // Lo que otro teléfono pasó a cuotas, descontado antes de enseñar cuánto queda (card YAL-741).
        SaldoInicialEnCuotasService.completarPendientes(de: tarjeta, context: modelContext)
        if let parte = parteActual, let terms = CreditCardReminderScheduler.installmentTerms(of: parte) {
            cuotas = min(max(terms.cuotas, SaldoInicialEnCuotasLogic.cuotasRange.lowerBound),
                         SaldoInicialEnCuotasLogic.cuotasRange.upperBound)
            montoTexto = textoDe(terms.monto)
            cuotaTexto = textoDe(SaldoInicialEnCuotasLogic.cuota(monto: terms.monto, cuotas: cuotas))
            proxima = calendar.startOfDay(for: terms.primerPago)
        } else {
            proxima = SaldoInicialEnCuotasLogic.proximaCuota(
                statementDay: tarjeta?.creditCardStatementDay, paymentDay: tarjeta?.creditCardPaymentDay, hoy: hoy,
                calendar: calendar) ?? calendar.startOfDay(for: hoy)
        }
        cargado = true
    }

    private func guardar() {
        guard problema == nil else { return }
        let ok: Bool
        switch modo {
        case .nueva(let saldo):
            ok = SaldoInicialEnCuotasService.pasar(de: saldo, monto: monto, cuotas: cuotas, proximaCuota: proxima,
                                                   context: modelContext) != nil
        case .editar(let parte):
            ok = SaldoInicialEnCuotasService.cambiar(parte, monto: monto, cuotas: cuotas, proximaCuota: proxima,
                                                     context: modelContext)
        }
        guard ok else {
            DS.Haptic.error()
            errorAlGuardar = true
            return
        }
        DS.Haptic.success()
        onSaved()
        dismiss()
    }

    private func devolver() {
        guard let parte = parteActual else { return }
        guard SaldoInicialEnCuotasService.devolver(parte, context: modelContext) else {
            DS.Haptic.error()
            errorAlGuardar = true
            return
        }
        DS.Haptic.warning()
        onSaved()
        dismiss()
    }
}
