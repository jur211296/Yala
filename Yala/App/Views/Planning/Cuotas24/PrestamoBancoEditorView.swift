//
//  PrestamoBancoEditorView.swift
//  Yala
//
//  Un préstamo del banco en el formulario de pagos planificados (YAL-393, opción 2A). Hasta el 11-dic tenía formulario
//  propio; ahora es el de siempre con la fila «Es un préstamo» encendida, que esconde frecuencia y «Cambia cada vez» y
//  enseña lo de aquí: monto financiado, TEA, cuotas, día de pago, primera cuota, «ya llevo pagadas», la cuota del banco,
//  el desembolso (solo al crear) y el resumen vivo de la cuota. `PrestamoBancoEditorView` queda como la puerta de
//  siempre (Planificados y el detalle del pago) al formulario con la fila encendida.
//
//  `PrestamoBorrador` es lo que se va escribiendo, el mismo en el asistente («Préstamo del banco») y en el formulario.
//

import SwiftData
import SwiftUI

// MARK: - La puerta de siempre

struct PrestamoBancoEditorView: View {
    /// `nil` = préstamo nuevo.
    let payment: ScheduledPayment?
    var onSaved: () -> Void = {}
    var onDelete: () -> Void = {}

    var body: some View {
        ScheduledPaymentEditorView(payment: payment, onDelete: onDelete, onSaved: { _ in onSaved() },
                                   startsAsLoan: true)
    }
}

// MARK: - Lo que se va escribiendo

/// Lo respondido de un préstamo, en el asistente y en el formulario. Los importes van como se escriben (con separadores);
/// el día de pago y la primera cuota van juntos: elegir uno mueve el otro (`ajustarTrasCambiarDia` /
/// `ajustarTrasCambiarPrimera`).
struct PrestamoBorrador: Equatable {
    var montoTexto = ""
    var sinIntereses = false
    /// La TEA en porcentaje, tal cual se escribe («18.5»).
    var teaTexto = ""
    var cuotas = 24
    var diaDePago: Int
    var primeraCuota: Date
    var pagadas = 0
    /// La persona tocó «¿Cuántas llevas pagadas?»: deja de seguir a lo que toca por fecha.
    var pagadasTocadas = false
    var cuotaBancoTexto = ""
    var registrarDesembolso = false
    var fechaDesembolso: Date

    /// Lo de un préstamo nuevo: 24 cuotas y la primera dentro de un mes, el mismo día.
    init(hoy: Date = .now, calendar: Calendar = .current) {
        let primera = PrestamoBancoLogic.primeraCuotaPropuesta(hoy: hoy, calendar: calendar)
        primeraCuota = primera
        diaDePago = calendar.component(.day, from: primera)
        fechaDesembolso = calendar.startOfDay(for: hoy)
    }

    /// Un préstamo guardado, para editarlo: lo que ya va pagado sale de su próxima fecha.
    static func cargado(_ d: PrestamoBancoLogic.Datos, nextDueDate: Date, dayOfMonth: Int?,
                        hoy: Date = .now, calendar: Calendar = .current) -> PrestamoBorrador {
        var b = PrestamoBorrador(hoy: hoy, calendar: calendar)
        // Con la coma de miles y la región de la persona, como el monto del formulario (nunca POSIX: ×100 al editar).
        b.montoTexto = AmountInputHelper.formatWithGrouping(d.monto)
        b.sinIntereses = d.tea == 0
        b.teaTexto = d.tea > 0 ? MontoEditableLocal.texto(d.tea * 100) : ""
        b.cuotas = d.cuotas
        b.primeraCuota = d.primerVencimiento
        b.diaDePago = dayOfMonth ?? calendar.component(.day, from: d.primerVencimiento)
        b.pagadas = min(d.cuotas - 1, PrestamoBancoLogic.pagadas(d, nextDueDate: nextDueDate, calendar: calendar))
        b.pagadasTocadas = true
        if PrestamoBancoLogic.esCuotaDelBanco(d) { b.cuotaBancoTexto = MontoEditableLocal.texto(d.cuotaPagada) }
        return b
    }

    private static func numero(_ texto: String) -> Double? {
        let valor = abs(AmountInputHelper.parseDecimal(texto))
        return valor.isFinite && valor > 0 ? valor : nil
    }

    var monto: Double? { Self.numero(montoTexto) }

    /// La TEA como fracción, o `nil` si falta (sin «Sin intereses» hay que escribirla).
    var tea: Double? {
        PrestamoBancoLogic.tea(porcentaje: Self.numero(teaTexto), sinIntereses: sinIntereses)
    }

    var cuotaBanco: Double? { Self.numero(cuotaBancoTexto) }

    /// Vacía (se paga la calculada) o un importe.
    var cuotaBancoValida: Bool {
        cuotaBancoTexto.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || cuotaBanco != nil
    }

    func cuotaCalculada(monto: Double?) -> Double? {
        guard let monto, let tea else { return nil }
        return CuotasCalculo.cuotaCalculada(monto: monto, tea: tea, cuotas: cuotas)
    }

    /// Los datos que se guardan, si todo lo del préstamo está: la cuota que se paga es la del banco si se escribió.
    func datos(monto: Double?, calendar: Calendar = .current) -> PrestamoBancoLogic.Datos? {
        guard let monto, let tea, cuotaBancoValida, CuotasCalculo.cuotasRange.contains(cuotas),
              let calculada = CuotasCalculo.cuotaCalculada(monto: monto, tea: tea, cuotas: cuotas) else { return nil }
        return PrestamoBancoLogic.Datos(monto: monto, tea: tea, cuotas: cuotas,
                                        primerVencimiento: calendar.startOfDay(for: primeraCuota),
                                        cuotaPagada: cuotaBanco ?? calculada)
    }

    func primeraEsPasada(hoy: Date = .now, calendar: Calendar = .current) -> Bool {
        PrestamoBancoLogic.primeraEsPasada(primeraCuota, hoy: hoy, calendar: calendar)
    }

    func pagadasAGuardar(hoy: Date = .now, calendar: Calendar = .current) -> Int {
        PrestamoBancoLogic.pagadasAGuardar(pagadas, primera: primeraCuota, cuotas: cuotas, hoy: hoy, calendar: calendar)
    }

    /// Se eligió otro día de pago: la primera cuota se queda en su mes y pasa a ese día.
    mutating func ajustarTrasCambiarDia(calendar: Calendar = .current) {
        let movida = PrestamoBancoLogic.conDiaDePago(diaDePago, enElMesDe: primeraCuota, calendar: calendar)
        if !calendar.isDate(movida, inSameDayAs: primeraCuota) { primeraCuota = movida }
    }

    /// Se eligió otra primera cuota: su día es el día de pago (salvo que sea el mismo recortado a un mes corto).
    mutating func ajustarTrasCambiarPrimera(calendar: Calendar = .current) {
        let enEseMes = PrestamoBancoLogic.conDiaDePago(diaDePago, enElMesDe: primeraCuota, calendar: calendar)
        if !calendar.isDate(enEseMes, inSameDayAs: primeraCuota) {
            diaDePago = calendar.component(.day, from: primeraCuota)
        }
    }

    /// Mientras la persona no lo toque, «¿Cuántas llevas pagadas?» sigue a las cuotas que ya vencieron.
    mutating func proponerPagadas(hoy: Date = .now, calendar: Calendar = .current) {
        guard !pagadasTocadas else { return }
        pagadas = PrestamoBancoLogic.pagadasPorFecha(primera: primeraCuota, cuotas: cuotas, hoy: hoy, calendar: calendar)
    }

    mutating func cambiarPagadas(en paso: Int) {
        pagadasTocadas = true
        pagadas = min(max(pagadas + paso, 0), max(cuotas - 1, 0))
    }
}

/// Los tres `onChange` que mantienen juntos el día de pago, la primera cuota y lo pagado. En su propio modificador para no
/// alargar el `body` (`swiftui-ds.md`, el compilador del CI: como mucho tres y de una línea).
struct PrestamoBorradorObservadores: ViewModifier {
    @Binding var borrador: PrestamoBorrador

    func body(content: Content) -> some View {
        content
            .onChange(of: borrador.diaDePago) { _, _ in borrador.ajustarTrasCambiarDia() }
            .onChange(of: borrador.primeraCuota) { _, _ in borrador.ajustarTrasCambiarPrimera(); borrador.proponerPagadas() }
            .onChange(of: borrador.cuotas) { _, _ in borrador.proponerPagadas() }
    }
}

// MARK: - Las secciones del formulario

/// Lo del préstamo dentro del formulario de pagos planificados, con la fila «Es un préstamo» encendida: el préstamo, el
/// resumen vivo de la cuota, cuándo se paga, la cuota del banco y, al crear, el desembolso.
struct PrestamoFormularioSecciones: View {
    private typealias T = L10n.PrestamoAsistente

    @Binding var borrador: PrestamoBorrador
    /// La moneda de la cuenta elegida: la del préstamo.
    let moneda: String
    /// El nombre de la cuenta, para el desembolso (`nil` sin cuenta).
    let cuentaNombre: String?
    /// Préstamo nuevo: solo entonces se ofrece registrar el desembolso.
    let esNuevo: Bool
    /// Tras tocar ✓ con algo pendiente: el préstamo se marca si falta algo.
    let marcaFalta: Bool

    @Environment(AppPreferences.self) private var appPreferences
    @ScaledMetric(relativeTo: .largeTitle) private var tamanoMonto: CGFloat = 28 // A11Y-DT: @ScaledMetric

    private enum Campo: Hashable { case monto, cuotaBanco }
    /// Al salir de un importe, se agrupa con la coma de miles («10000» → «10,000.00»), como el monto del formulario.
    @FocusState private var enfocado: Campo?

    var body: some View {
        VStack(spacing: DS.Spacing.xxl) {
            prestamo
            PrestamoResumenVivo(datos: borrador.datos(monto: borrador.monto), moneda: moneda,
                                pagadas: borrador.pagadasAGuardar())
            cuando
            banco
            if esNuevo {
                desembolso
            }
        }
        .modifier(PrestamoBorradorObservadores(borrador: $borrador))
        .onChange(of: enfocado) { viejo, _ in agrupar(viejo) }
    }

    private func agrupar(_ campo: Campo?) {
        switch campo {
        case .monto:
            if let monto = borrador.monto { borrador.montoTexto = AmountInputHelper.formatWithGrouping(monto) }
        case .cuotaBanco:
            if let cuota = borrador.cuotaBanco { borrador.cuotaBancoTexto = AmountInputHelper.formatWithGrouping(cuota) }
        case nil:
            break
        }
    }

    private var prestamo: some View {
        SectionBox(title: Cuotas24Text.prestamoLoan) {
            VStack(spacing: DS.Spacing.none) {
                HStack(alignment: .center, spacing: DS.Spacing.md) {
                    icono("banknote")
                    Text(Cuotas24Text.prestamoPrincipal)
                    Spacer(minLength: DS.Spacing.sm)
                    VStack(alignment: .trailing, spacing: DS.Spacing.xxs) {
                        Text(moneda)
                            .font(DS.Typography.caption)
                            .foregroundStyle(.secondary)
                        TextField("", text: $borrador.montoTexto,
                                  prompt: Text(verbatim: "0.00").foregroundStyle(.tertiary))
                            .amountKeyboard()
                            .multilineTextAlignment(.trailing)
                            .font(.system(size: tamanoMonto, weight: .bold))
                            .focused($enfocado, equals: .monto)
                            .accessibilityLabel(Cuotas24Text.prestamoPrincipal)
                            .accessibilityIdentifier("prestamo_editor_principal")
                    }
                }
                .padding()
                .background(marcaFalta && borrador.monto == nil ? Color.hotPink.opacity(0.10) : Color.clear)

                SubsectionDivider()
                Toggle(isOn: $borrador.sinIntereses) {
                    HStack(spacing: DS.Spacing.md) {
                        icono("percent")
                        Text(Cuotas24Text.prestamoNoInterest)
                    }
                }
                .padding()
                .accessibilityIdentifier("prestamo_editor_no_interest")

                if !borrador.sinIntereses {
                    SubsectionDivider()
                    HStack(spacing: DS.Spacing.md) {
                        icono("chart.line.uptrend.xyaxis")
                        Text(Cuotas24Text.prestamoRate)
                        Spacer(minLength: DS.Spacing.sm)
                        TextField("", text: $borrador.teaTexto,
                                  prompt: Text(verbatim: "0.0").foregroundStyle(.tertiary))
                            .amountKeyboard()
                            .multilineTextAlignment(.trailing)
                            .font(DS.Typography.headline)
                            .frame(maxWidth: 120)
                            .accessibilityLabel(Cuotas24Text.prestamoRate)
                            .accessibilityIdentifier("prestamo_editor_rate")
                    }
                    .padding()
                    .background(marcaFalta && borrador.tea == nil ? Color.hotPink.opacity(0.10) : Color.clear)
                }

                SubsectionDivider()
                Stepper(value: $borrador.cuotas, in: CuotasCalculo.cuotasRange) {
                    HStack(spacing: DS.Spacing.md) {
                        icono("number")
                        Text(Cuotas24Text.prestamoCount)
                        Spacer(minLength: DS.Spacing.sm)
                        Text(verbatim: "\(borrador.cuotas)")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }
                .padding()
                .accessibilityIdentifier("prestamo_editor_count")
            }
        }
    }

    private var cuando: some View {
        SectionBox(title: L10n.UXL10.when) {
            VStack(spacing: DS.Spacing.none) {
                HStack(spacing: DS.Spacing.md) {
                    icono("calendar")
                    Text(T.diaDePago)
                    Spacer(minLength: DS.Spacing.sm)
                    Picker(T.diaDePago, selection: $borrador.diaDePago) {
                        ForEach(1...31, id: \.self) { dia in
                            Text(verbatim: "\(dia)").tag(dia)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .accessibilityLabel(T.diaDePago)
                    .accessibilityIdentifier("prestamo_editor_pay_day")
                }
                .padding(.horizontal)
                .padding(.vertical, DS.Spacing.sm)

                SubsectionDivider()
                DatePicker(selection: $borrador.primeraCuota, displayedComponents: .date) {
                    HStack(spacing: DS.Spacing.md) {
                        icono("calendar.badge.clock")
                        Text(Cuotas24Text.prestamoFirstDue)
                    }
                }
                .padding()
                .accessibilityIdentifier("prestamo_editor_first_due")

                if borrador.primeraEsPasada() {
                    SubsectionDivider()
                    VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                        Stepper {
                            HStack(spacing: DS.Spacing.md) {
                                icono("checkmark.circle")
                                Text(Cuotas24Text.prestamoAlreadyPaid)
                                Spacer(minLength: DS.Spacing.sm)
                                Text(verbatim: "\(borrador.pagadas)")
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                            }
                        } onIncrement: {
                            borrador.cambiarPagadas(en: 1)
                        } onDecrement: {
                            borrador.cambiarPagadas(en: -1)
                        }
                        .accessibilityIdentifier("prestamo_editor_already_paid")
                        Text(T.pagadasDetalle)
                            .font(DS.Typography.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding()
                }
            }
        }
    }

    private var banco: some View {
        SectionBox(title: Cuotas24Text.prestamoBank) {
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                HStack(spacing: DS.Spacing.md) {
                    icono("building.columns")
                    Text(Cuotas24Text.prestamoBankInstallment)
                    Spacer(minLength: DS.Spacing.sm)
                    TextField("", text: $borrador.cuotaBancoTexto,
                              prompt: Text(calculadaTexto ?? "0.00").foregroundStyle(.tertiary))
                        .amountKeyboard()
                        .multilineTextAlignment(.trailing)
                        .font(DS.Typography.headline)
                        .frame(maxWidth: 140)
                        .focused($enfocado, equals: .cuotaBanco)
                        .accessibilityLabel(Cuotas24Text.prestamoBankInstallment)
                        .accessibilityIdentifier("prestamo_editor_bank_installment")
                }
                Text(Cuotas24Text.prestamoBankInstallmentFooter)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
            }
            .padding()
        }
    }

    private var desembolso: some View {
        VStack(spacing: DS.Spacing.none) {
            Toggle(isOn: $borrador.registrarDesembolso) {
                HStack(spacing: DS.Spacing.md) {
                    icono("arrow.down.circle")
                    VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                        Text(T.desembolsoComoIngreso)
                        Text(cuentaNombre.map { T.desembolsoSiDetalle($0) } ?? T.desembolsoSinCuenta)
                            .font(DS.Typography.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .disabled(cuentaNombre == nil)
            .padding()
            .accessibilityIdentifier("prestamo_editor_disbursement")

            if borrador.registrarDesembolso && cuentaNombre != nil {
                SubsectionDivider()
                DatePicker(T.desembolsoFecha, selection: $borrador.fechaDesembolso, in: ...Date.now,
                           displayedComponents: .date)
                    .padding()
                    .accessibilityIdentifier("prestamo_editor_disbursement_date")
            }
        }
        .solidCard()
    }

    private var calculadaTexto: String? {
        borrador.cuotaCalculada(monto: borrador.monto).map {
            appPreferences.currency($0, currencyCode: moneda, forceFullPrecision: true)
        }
    }

    private func icono(_ nombre: String) -> some View {
        Image(systemName: nombre)
            .foregroundStyle(.secondary)
            .frame(width: 24)
            .accessibilityHidden(true)
    }
}

// MARK: - El resumen vivo

/// «Tu cuota cada mes», grande, con el interés total y cuándo terminas; la TCEA si la cuota es la del banco y el avance si
/// ya van cuotas pagadas. Sin datos, dice qué falta para verla. Lo usan el formulario y el resumen del asistente.
struct PrestamoResumenVivo: View {
    private typealias T = L10n.PrestamoAsistente

    let datos: PrestamoBancoLogic.Datos?
    let moneda: String
    let pagadas: Int

    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.yalaTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            Text(T.resumenCuota)
                .font(DS.Typography.subheadlineEmphasized)
                .foregroundStyle(.secondary)
            if let datos, let plan = datos.plan {
                lleno(datos, plan: plan)
            } else {
                Text(T.resumenVacio)
                    .font(DS.Typography.body)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("prestamo_resumen_vacio")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(DS.Spacing.lg)
        .solidCard()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("prestamo_resumen_vivo")
    }

    @ViewBuilder
    private func lleno(_ datos: PrestamoBancoLogic.Datos, plan: CuotasCalculo.Plan) -> some View {
        Text(dinero(datos.cuotaPagada))
            .font(DS.Typography.largeTitle.weight(.bold))
            .monospacedDigit()
            .contentTransition(.numericText())
            .dsAnimation(DS.Animation.number, value: datos.cuotaPagada, reduceMotion: reduceMotion)
            .minimumScaleFactor(0.6)
            .lineLimit(1)
            .accessibilityIdentifier("prestamo_editor_calculated")
        AdaptiveRowStack {
            Text(Cuotas24Text.prestamoInterestTotal)
                .foregroundStyle(.secondary)
        } trailing: {
            Text(dinero(plan.interesTotal)).monospacedDigit()
        }
        .font(DS.Typography.subheadline)
        .accessibilityIdentifier("prestamo_editor_interest")
        if PrestamoBancoLogic.esCuotaDelBanco(datos), let tcea = PrestamoBancoLogic.tcea(datos) {
            AdaptiveRowStack {
                Text(Cuotas24Text.prestamoTCEA(Cuotas24Text.percent(tcea)))
                    .foregroundStyle(.secondary)
            } trailing: {
                Text(Cuotas24Text.prestamoDetailOtherCharges(dinero(PrestamoBancoLogic.otrosCargos(datos))))
                    .foregroundStyle(.secondary)
            }
            .font(DS.Typography.caption)
            .accessibilityIdentifier("prestamo_editor_tcea")
        }
        if pagadas > 0 {
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                ProgressView(value: Double(pagadas), total: Double(max(datos.cuotas, 1)))
                    .tint(theme.accent)
                    .accessibilityHidden(true)
                Text(Cuotas24Text.prestamoDetailProgress(pagadas, datos.cuotas))
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
            }
        }
        Text(Cuotas24Text.prestamoEnds(Cuotas24Text.month(
            PrestamoBancoLogic.ultimoVencimiento(datos, calendar: .current))))
            .font(DS.Typography.caption)
            .foregroundStyle(.secondary)
    }

    private func dinero(_ valor: Double) -> String {
        appPreferences.currency(valor, currencyCode: moneda, forceFullPrecision: true)
    }
}
