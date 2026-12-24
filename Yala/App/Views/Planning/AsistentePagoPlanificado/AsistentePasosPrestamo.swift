//
//  AsistentePasosPrestamo.swift
//  Yala
//
//  Las preguntas propias de «Préstamo del banco» en «Nuevo pago planificado» (YAL-393): tasa, cuotas, día de pago,
//  primera cuota, cuántas van pagadas, la cuota del banco, el desembolso y el resumen con la cuota calculada. Nombre,
//  cuenta y monto son las del asistente de siempre. Lo respondido vive en `AsistentePagoPlanificadoEstado.prestamo`.
//

import SwiftUI

struct AsistentePasosPrestamo: View {
    typealias Paso = AsistentePagoPlanificadoLogica.Paso
    private typealias T = L10n.PrestamoAsistente
    private typealias A = L10n.AsistentePagoPlanificado

    @Bindable var estado: AsistentePagoPlanificadoEstado
    let paso: Paso
    /// La moneda de la cuenta elegida: la del préstamo.
    let moneda: String
    /// El nombre de la cuenta elegida (`nil` sin cuenta: el desembolso no se puede registrar).
    let cuentaNombre: String?
    /// «Visa · USD», como la fila «Cuenta» del resumen de siempre.
    let valorCuenta: String

    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @FocusState private var campoEnfocado: Bool
    /// El selector del logo del banco, abierto desde el resumen (YAL-395).
    @State private var muestraBanco = false

    /// Las cuotas que más se ven en un préstamo de consumo o vehicular.
    static let cuotasHabituales = [6, 12, 18, 24, 36, 48, 60]
    /// Los días de cobro más habituales; los demás, en «Otro día».
    static let diasHabituales = [1, 5, 10, 15, 20, 25, 30]

    var body: some View {
        switch paso {
        case .prestamoTasa: tasa
        case .prestamoCuotas: cuotas
        case .prestamoDia: dia
        case .prestamoPrimera: primera
        case .prestamoPagadas: pagadas
        case .prestamoCuotaBanco: cuotaBanco
        case .prestamoDesembolso: desembolso
        case .resumen: resumen
        default: EmptyView()
        }
    }

    // MARK: - Tasa

    private var tasa: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            if !estado.prestamo.sinIntereses {
                AsistenteTarjeta(esCampo: true) {
                    HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.sm) {
                        TextField("", text: $estado.prestamo.teaTexto, prompt: Text(verbatim: "0.0").yalaFieldPrompt())
                            .font(DS.Typography.largeTitle.weight(.bold))
                            .yalaFieldText()
                            .amountKeyboard()
                            .focused($campoEnfocado)
                            .accessibilityLabel(Cuotas24Text.prestamoRate)
                            .accessibilityIdentifier("asistente_prestamo_tea")
                        Text(verbatim: "%")
                            .font(DS.Typography.title2)
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                    }
                    .padding(DS.Spacing.lg)
                }
            }
            AsistenteTarjeta {
                Toggle(Cuotas24Text.prestamoNoInterest, isOn: $estado.prestamo.sinIntereses)
                    .font(DS.Typography.body)
                    .padding(.horizontal, DS.Spacing.lg)
                    .padding(.vertical, DS.Spacing.md)
                    .accessibilityIdentifier("asistente_prestamo_sin_intereses")
            }
            calculadaPie
        }
        .onChange(of: estado.prestamo.sinIntereses) { _, sin in if sin { campoEnfocado = false } }
    }

    // MARK: - Cuotas

    private var cuotas: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            FlowLayout(spacing: DS.Spacing.sm) {
                ForEach(Self.cuotasHabituales, id: \.self) { numero in
                    TutorialChip(title: "\(numero)", isOn: estado.prestamo.cuotas == numero,
                                 id: "asistente_prestamo_cuotas_\(numero)") {
                        estado.prestamo.cuotas = numero
                    }
                }
            }
            AsistenteTarjeta {
                Stepper(value: $estado.prestamo.cuotas, in: CuotasCalculo.cuotasRange) {
                    HStack {
                        Text(Cuotas24Text.prestamoCount)
                        Spacer(minLength: DS.Spacing.sm)
                        Text(verbatim: "\(estado.prestamo.cuotas)")
                            .font(DS.Typography.headline)
                            .monospacedDigit()
                    }
                }
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.vertical, DS.Spacing.md)
                .accessibilityIdentifier("asistente_prestamo_cuotas")
            }
            calculadaPie
        }
    }

    // MARK: - Día de pago

    private var dia: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            FlowLayout(spacing: DS.Spacing.sm) {
                ForEach(Self.diasHabituales, id: \.self) { numero in
                    TutorialChip(title: "\(numero)", isOn: estado.prestamo.diaDePago == numero,
                                 id: "asistente_prestamo_dia_\(numero)") {
                        estado.prestamo.diaDePago = numero
                    }
                }
            }
            AsistenteTarjeta {
                HStack(spacing: DS.Spacing.sm) {
                    Text(A.otroDia)
                        .font(DS.Typography.body)
                    Spacer(minLength: DS.Spacing.sm)
                    Picker(A.otroDia, selection: $estado.prestamo.diaDePago) {
                        ForEach(1...31, id: \.self) { numero in
                            Text(verbatim: "\(numero)").tag(numero)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .accessibilityLabel(T.diaDePago)
                    .accessibilityIdentifier("asistente_prestamo_otro_dia")
                }
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.vertical, DS.Spacing.sm)
            }
        }
    }

    // MARK: - Primera cuota

    private var primera: some View {
        AsistenteTarjeta {
            DatePicker(Cuotas24Text.prestamoFirstDue, selection: $estado.prestamo.primeraCuota,
                       displayedComponents: .date)
                .datePickerStyle(.graphical)
                .padding(DS.Spacing.md)
                .accessibilityIdentifier("asistente_prestamo_primera")
        }
    }

    // MARK: - Pagadas

    private var pagadas: some View {
        AsistenteTarjeta {
            VStack(alignment: .leading, spacing: DS.Spacing.md) {
                HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.sm) {
                    Text(verbatim: "\(estado.prestamo.pagadas)")
                        .font(DS.Typography.largeTitle.weight(.bold))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Spacer(minLength: DS.Spacing.sm)
                    Stepper {
                        Text(Cuotas24Text.prestamoAlreadyPaid)
                    } onIncrement: {
                        estado.prestamo.cambiarPagadas(en: 1)
                    } onDecrement: {
                        estado.prestamo.cambiarPagadas(en: -1)
                    }
                    .labelsHidden()
                    .accessibilityLabel(Cuotas24Text.prestamoAlreadyPaid)
                    .accessibilityValue(Cuotas24Text.prestamoDetailProgress(estado.prestamo.pagadas,
                                                                            estado.prestamo.cuotas))
                    .accessibilityIdentifier("asistente_prestamo_pagadas")
                }
                ProgressView(value: Double(estado.prestamo.pagadas), total: Double(max(estado.prestamo.cuotas, 1)))
                    .accessibilityHidden(true)
                Text(Cuotas24Text.prestamoDetailProgress(estado.prestamo.pagadas, estado.prestamo.cuotas))
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            .padding(DS.Spacing.lg)
        }
    }

    // MARK: - Cuota del banco

    private var cuotaBanco: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            AsistenteTarjeta(esCampo: true) {
                HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.sm) {
                    Text(CurrencyCode(rawValue: moneda)?.symbol ?? moneda)
                        .font(DS.Typography.title2)
                        .foregroundStyle(.secondary)
                        .accessibilityLabel(moneda)
                    TextField("", text: $estado.prestamo.cuotaBancoTexto,
                              prompt: Text(verbatim: calculada.map { AmountInputHelper.formatWithGrouping($0) } ?? "0")
                                .yalaFieldPrompt())
                        .font(DS.Typography.largeTitle.weight(.bold))
                        .yalaFieldText()
                        .amountKeyboard()
                        .focused($campoEnfocado)
                        .accessibilityLabel(Cuotas24Text.prestamoBankInstallment)
                        .accessibilityIdentifier("asistente_prestamo_cuota_banco")
                }
                .padding(DS.Spacing.lg)
            }
            calculadaPie
        }
    }

    // MARK: - Desembolso

    private var desembolso: some View {
        VStack(spacing: DS.Spacing.sm) {
            AsistenteOpcion(titulo: T.desembolsoNo, detalle: T.desembolsoNoDetalle, icono: "minus.circle",
                            elegida: !estado.prestamo.registrarDesembolso, id: "asistente_prestamo_desembolso_no") {
                estado.prestamo.registrarDesembolso = false
            }
            AsistenteOpcion(titulo: T.desembolsoSi,
                            detalle: cuentaNombre.map { T.desembolsoSiDetalle($0) } ?? T.desembolsoSinCuenta,
                            icono: "arrow.down.circle",
                            elegida: estado.prestamo.registrarDesembolso, id: "asistente_prestamo_desembolso_si") {
                estado.prestamo.registrarDesembolso = true
            }
            .disabled(cuentaNombre == nil)
            if estado.prestamo.registrarDesembolso && cuentaNombre != nil {
                AsistenteTarjeta {
                    DatePicker(T.desembolsoFecha, selection: $estado.prestamo.fechaDesembolso, in: ...Date.now,
                               displayedComponents: .date)
                        .padding(DS.Spacing.md)
                        .accessibilityIdentifier("asistente_prestamo_desembolso_fecha")
                }
            }
        }
    }

    // MARK: - Resumen

    private var resumen: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.lg) {
            PrestamoResumenVivo(datos: estado.prestamoDatos, moneda: moneda,
                                pagadas: estado.prestamo.pagadasAGuardar())
            AsistenteTarjeta {
                fila(.tipo, A.resumenTipo, T.tipo)
                separador
                fila(.nombre, A.resumenNombre, AsistentePagoPlanificadoLogica.nombreLimpio(estado.draft.name))
                separador
                filaBanco
                if estado.tieneCuentas {
                    separador
                    fila(.cuenta, A.resumenCuenta, valorCuenta)
                }
                separador
                fila(.monto, Cuotas24Text.prestamoPrincipal, estado.monto.map(dinero) ?? "—")
                separador
                fila(.prestamoTasa, Cuotas24Text.prestamoRate, valorTasa)
                separador
                fila(.prestamoCuotas, Cuotas24Text.prestamoCount, "\(estado.prestamo.cuotas)")
            }
            AsistenteTarjeta {
                fila(.prestamoDia, T.diaDePago, A.elDia(estado.prestamo.diaDePago))
                separador
                fila(.prestamoPrimera, Cuotas24Text.prestamoFirstDue,
                     ScheduledPaymentDateText.dayMonthLong(estado.prestamo.primeraCuota))
                if estado.prestamo.primeraEsPasada() {
                    separador
                    fila(.prestamoPagadas, Cuotas24Text.prestamoAlreadyPaid, "\(estado.prestamo.pagadasAGuardar())")
                }
                separador
                fila(.prestamoCuotaBanco, Cuotas24Text.prestamoBankInstallment,
                     estado.prestamo.cuotaBanco.map(dinero) ?? T.resumenCuotaCalculada)
                separador
                fila(.prestamoDesembolso, T.resumenDesembolso, valorDesembolso)
            }
        }
    }

    /// «Logo del banco» (YAL-395): no es un paso; se cambia desde aquí. Lo elegido viaja en `estado.extras`, que el
    /// creador del préstamo ya guarda (`AsistentePrestamoCreador`).
    private var filaBanco: some View {
        let nombre = AsistentePagoPlanificadoLogica.nombreLimpio(estado.draft.name)
        return AsistenteResumenFila(
            etiqueta: BancoLogoText.titulo,
            valor: BancoLogoCatalogo.valorFila(brandLogoID: estado.extras.brandLogoID,
                                               tieneFoto: estado.extras.customLogoData != nil, nombre: nombre),
            id: "asistente_pago_resumen_banco"
        ) {
            muestraBanco = true
        }
        .sheet(isPresented: $muestraBanco) {
            BancoLogoPickerSheet(brandLogoID: $estado.extras.brandLogoID,
                                 customLogoData: $estado.extras.customLogoData,
                                 paymentName: nombre, accountName: cuentaNombre)
        }
    }

    private var separador: some View {
        Divider().padding(.leading, DS.Spacing.lg)
    }

    private func fila(_ destino: Paso, _ etiqueta: String, _ valor: String) -> some View {
        AsistenteResumenFila(etiqueta: etiqueta, valor: valor, id: "asistente_pago_resumen_\(destino.rawValue)") {
            estado.navegador.cambiar(destino, desde: .resumen)
        }
    }

    private var valorTasa: String {
        guard let tea = estado.prestamo.tea else { return "—" }
        return tea == 0 ? Cuotas24Text.prestamoNoInterest : Cuotas24Text.percent(tea)
    }

    private var valorDesembolso: String {
        guard estado.prestamo.registrarDesembolso, cuentaNombre != nil else { return T.resumenNoSeRegistra }
        return T.resumenIngreso(ScheduledPaymentDateText.dayMonthLong(estado.prestamo.fechaDesembolso))
    }

    // MARK: - Piezas

    private var calculada: Double? { estado.prestamo.cuotaCalculada(monto: estado.monto) }

    /// «Cuota calculada: S/ 494.88» bajo la pregunta: se ve cambiar al tocar la tasa o las cuotas.
    @ViewBuilder
    private var calculadaPie: some View {
        if let calculada {
            Text(T.cuotaCalculada(dinero(calculada)))
                .font(DS.Typography.subheadlineEmphasized)
                .foregroundStyle(.secondary)
                .contentTransition(.numericText())
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier("asistente_prestamo_calculada")
        }
    }

    private func dinero(_ valor: Double) -> String {
        appPreferences.currency(valor, currencyCode: moneda, forceFullPrecision: true)
    }
}
