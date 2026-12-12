//
//  CompraEnCuotasEditorView.swift
//  Yala
//
//  El formulario de una compra en cuotas (Cuotas 2.4, decisión `registro_cuotas: C`): el mismo desde el chip Cuotas
//  (compra nueva: crea el gasto entero en la fecha de la compra) y desde el gasto («Pasar a cuotas» o «Editar cuotas»,
//  donde la compra ya existe y solo se eligen las cuotas).
//

import SwiftData
import SwiftUI

struct CompraEnCuotasEditorView: View {
    enum Modo {
        case nueva
        case convertir(TransactionItem)
        case editar(TransactionItem)

        var item: TransactionItem? {
            switch self {
            case .nueva: return nil
            case .convertir(let item), .editar(let item): return item
            }
        }
    }

    let modo: Modo
    var onSaved: () -> Void = {}
    /// Ventas en cuotas 2.4: en el alta compartida («＋ Compra o venta en cuotas»), el «Compré | Vendí» de arriba.
    var tipo: Binding<CuotasAltaTipo>?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    // Compra (solo al crearla desde el chip)
    @State private var descripcion = ""
    @State private var montoTexto = ""
    @State private var tarjetas: [Account] = []
    @State private var tarjetaID: PersistentIdentifier?
    @State private var fecha = Date.now
    @State private var subcategoria: Subcategory?
    @State private var showsCategorias = false

    // Cuotas
    @State private var cuotas = 6
    @State private var conIntereses = false
    @State private var teaTexto = ""
    @State private var mesesDeGracia = 0
    @State private var errorMessage: String?
    @State private var cargado = false
    /// «Poner las fechas de la tarjeta» (decisión 4A): el formulario de la cuenta, con la tarjeta.
    @State private var editaFechasDeLaTarjeta = false

    private var calendar: Calendar { .current }

    var body: some View {
        NavigationStack {
            Form {
                if let tipo, case .nueva = modo {
                    Section { CuotasAltaTipoPicker(tipo: tipo) }
                }
                if case .nueva = modo { compraSection }
                cuotasSection
                resumenSection
                if let errorMessage {
                    Section { Text(errorMessage).foregroundStyle(Color.hotPink).font(DS.Typography.caption) }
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
                    YalaSaveButton(action: guardar, isDisabled: !puedeGuardar, disabledHint: Cuotas24Text.editorMissing,
                                   accessibilityID: "cuotas_editor_save")
                }
            }
            .sheet(isPresented: $showsCategorias) {
                SubcategorySelectorSheet(selectedSubcategory: $subcategoria, transactionType: .expense)
            }
            .sheet(isPresented: $editaFechasDeLaTarjeta) {
                if let card = tarjetaSeleccionada {
                    AccountFormView(existingNames: otrosNombresDeCuenta(que: card), accountToEdit: card)
                }
            }
            .onAppear(perform: cargar)
        }
    }

    private var titulo: String {
        switch modo {
        case .nueva: return Cuotas24Text.editorNewTitle
        case .convertir: return Cuotas24Text.editorConvertTitle
        case .editar: return Cuotas24Text.editorEditTitle
        }
    }

    // MARK: - Secciones

    private var compraSection: some View {
        Section(Cuotas24Text.editorPurchase) {
            TextField(Cuotas24Text.editorDescription, text: $descripcion,
                      prompt: Text(Cuotas24Text.editorDescriptionPlaceholder))
                .accessibilityIdentifier("cuotas_editor_description")
            TextField(Cuotas24Text.editorAmount, text: $montoTexto, prompt: Text(Cuotas24Text.editorAmount))
                .amountKeyboard()
                .accessibilityIdentifier("cuotas_editor_amount")
            Picker(Cuotas24Text.editorCard, selection: $tarjetaID) {
                ForEach(tarjetas) { card in
                    Text(card.name).tag(Optional(card.persistentModelID))
                }
            }
            .accessibilityIdentifier("cuotas_editor_card")
            DatePicker(Cuotas24Text.editorDate, selection: $fecha, in: ...Date.now, displayedComponents: .date)
            Button {
                showsCategorias = true
            } label: {
                HStack {
                    Text(Cuotas24Text.editorCategory).foregroundStyle(.primary)
                    Spacer()
                    Text(subcategoria?.name ?? Cuotas24Text.editorChooseCategory)
                        .foregroundStyle(Color(uiColor: .secondaryLabel))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("cuotas_editor_category")
        }
    }

    private var cuotasSection: some View {
        Section {
            Stepper(value: $cuotas, in: 2...60) {
                HStack {
                    Text(Cuotas24Text.editorCount)
                    Spacer()
                    Text("\(cuotas)").monospacedDigit().foregroundStyle(Color(uiColor: .secondaryLabel))
                }
            }
            .accessibilityIdentifier("cuotas_editor_count")
            Toggle(Cuotas24Text.editorWithInterest, isOn: $conIntereses)
                .accessibilityIdentifier("cuotas_editor_with_interest")
            if conIntereses {
                // El pie de la TEA va en su fila, no en el de la sección: ese es siempre la frase del corte (4A).
                VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                    TextField(Cuotas24Text.editorRate, text: $teaTexto, prompt: Text(Cuotas24Text.editorRate))
                        .amountKeyboard()
                        .accessibilityIdentifier("cuotas_editor_rate")
                    Text(Cuotas24Text.editorRateFooter)
                        .font(DS.Typography.caption)
                        .foregroundStyle(Color(uiColor: .secondaryLabel))
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("cuotas_editor_rate_footer")
                }
            }
            // El selector dice la fecha del pago («5 feb 2027»), no solo el mes (decisión 4A de Jürgen, 11-dic-2026).
            // Con texto de accesibilidad la fecha baja bajo el rótulo: al lado se cortaba («22 e…027» en el SE a AX5).
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                    Text(Cuotas24Text.editorFirstPayment)
                    // El rótulo de un `Picker` de menú no salta de línea; el de un `Menu` sí.
                    Menu {
                        primeraCuotaPicker
                    } label: {
                        HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.xs) {
                            Text(Cuotas24Text.day(primerPago(gracia: mesesDeGracia)))
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                            Image(systemName: "chevron.up.chevron.down")
                                .imageScale(.small)
                                .accessibilityHidden(true)
                        }
                    }
                    .accessibilityLabel(Cuotas24Text.editorFirstPayment)
                    .accessibilityValue(Cuotas24Text.day(primerPago(gracia: mesesDeGracia)))
                    .accessibilityIdentifier("cuotas_editor_first_payment")
                }
            } else {
                primeraCuotaPicker
            }
        } header: {
            Text(Cuotas24Text.editorInstallments)
        } footer: {
            primeraCuotaFooter
        }
    }

    /// Debajo de «Primera cuota», siempre (también con intereses): en qué corte entra y qué día se paga. Sin fechas en
    /// la tarjeta, además, el botón para ponerlas.
    private var primeraCuotaPicker: some View {
        Picker(Cuotas24Text.editorFirstPayment, selection: $mesesDeGracia) {
            ForEach(0..<4, id: \.self) { extra in
                Text(Cuotas24Text.day(primerPago(gracia: extra))).tag(extra)
            }
        }
        .accessibilityIdentifier("cuotas_editor_first_payment")
    }

    private var primeraCuotaFooter: some View {
        let frase = primeraCuota(gracia: mesesDeGracia).frase
        return VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            Text(Cuotas24Text.primeraCuota(frase))
                .accessibilityIdentifier("cuotas_editor_first_payment_footer")
            if frase.ofrecePonerFechas, tarjetaSeleccionada != nil {
                Button(Cuotas24Text.editorSetCardDates) { editaFechasDeLaTarjeta = true }
                    .font(DS.Typography.caption.weight(.semibold))
                    .foregroundStyle(.thAccentText)
                    .buttonStyle(.borderless)
                    .accessibilityIdentifier("cuotas_editor_set_card_dates")
            }
        }
    }

    @ViewBuilder
    private var resumenSection: some View {
        if let plan = planActual {
            Section {
                fila(Cuotas24Text.editorSummaryInstallment, plan.cuota, id: "cuotas_editor_summary_installment")
                if plan.interesTotal > 0 {
                    fila(Cuotas24Text.editorSummaryInterest, plan.interesTotal, id: "cuotas_editor_summary_interest")
                }
                fila(Cuotas24Text.editorSummaryTotal, plan.totalPagado, id: "cuotas_editor_summary_total")
            } header: {
                Text(Cuotas24Text.editorSummary)
            } footer: {
                VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                    if let ultima = plan.filas.last?.cuota, CuotasCalculo.cents(ultima) != CuotasCalculo.cents(plan.cuota) {
                        Text(Cuotas24Text.editorLastAbsorbs(dinero(ultima)))
                    }
                    Text(Cuotas24Text.editorCountsWhole)
                }
            }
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

    private var moneda: String {
        modo.item?.currencyCode ?? tarjetaSeleccionada?.currencyCode ?? appPreferences.defaultCurrencyCode.rawValue
    }

    private func dinero(_ valor: Double) -> String {
        appPreferences.currency(valor, currencyCode: moneda, forceFullPrecision: true)
    }

    private var tarjetaSeleccionada: Account? {
        if let item = modo.item { return item.account }
        return tarjetas.first { $0.persistentModelID == tarjetaID }
    }

    private var monto: Double {
        if let item = modo.item { return abs(item.amount) }
        return abs(AmountInputHelper.parseDecimal(montoTexto))
    }

    private var tea: Double {
        guard conIntereses else { return 0 }
        let pct = AmountInputHelper.parseDecimal(teaTexto)
        return pct.isFinite && pct > 0 ? pct / 100 : 0
    }

    private var planActual: CuotasCalculo.Plan? {
        guard monto > 0 else { return nil }
        return CuotasCalculo.plan(monto: monto, tea: tea, cuotas: cuotas)
    }

    private var puedeGuardar: Bool {
        guard planActual != nil else { return false }
        if case .nueva = modo { return tarjetaSeleccionada != nil && subcategoria != nil }
        return true
    }

    /// El primer pago que toca por el corte de la tarjeta, más los meses de gracia que dio el banco.
    private func primerPago(gracia: Int) -> Date {
        primeraCuota(gracia: gracia).pago
    }

    /// La primera cuota y su frase. En una compra nueva cuenta desde la fecha de la compra; al pasar a cuotas o editar
    /// un gasto ya guardado, también desde hoy (si el corte de la compra ya cerró, el banco factura desde el siguiente).
    private func primeraCuota(gracia: Int) -> CompraEnCuotasLogic.PrimeraCuota {
        let card = tarjetaSeleccionada
        let hoy: Date?
        if case .nueva = modo { hoy = nil } else { hoy = .now }
        return CompraEnCuotasLogic.primeraCuota(
            fechaCompra: modo.item?.date ?? fecha, hoy: hoy, statementDay: card?.creditCardStatementDay,
            paymentDay: card?.creditCardPaymentDay, mesesDeGracia: gracia, calendar: calendar)
    }

    /// Los nombres de las demás cuentas, para que el formulario de la tarjeta no deje repetir uno.
    private func otrosNombresDeCuenta(que card: Account) -> [String] {
        do {
            return try modelContext.fetch(FetchDescriptor<Account>())
                .filter { $0.persistentModelID != card.persistentModelID }
                .map(\.name)
        } catch {
            #if DEBUG
            print("CompraEnCuotasEditorView: Error: \(error)")
            #endif
            return []
        }
    }

    private func cargar() {
        guard !cargado else { return }
        cargado = true
        tarjetas = CompraEnCuotasService.tarjetas(context: modelContext)
        if tarjetaID == nil { tarjetaID = tarjetas.first?.persistentModelID }
        guard case .editar(let item) = modo,
              let terms = CreditCardReminderScheduler.installmentTerms(of: item) else { return }
        cuotas = min(max(terms.cuotas, 2), 60)
        conIntereses = terms.tea > 0
        if terms.tea > 0 {
            teaTexto = MontoEditableLocal.texto(terms.tea * 100)
        }
        let base = primerPago(gracia: 0)
        mesesDeGracia = min(3, max(0, CuotasCalculo.meses(desde: base, hasta: terms.primerPago, calendar: calendar)))
    }

    private func guardar() {
        guard puedeGuardar else { return }
        let primero = primerPago(gracia: mesesDeGracia)
        let ok: Bool
        switch modo {
        case .nueva:
            guard let card = tarjetaSeleccionada, let sub = subcategoria else { return }
            ok = CompraEnCuotasService.crear(
                nota: descripcion, monto: monto, tarjeta: card, subcategoria: sub, fecha: fecha, cuotas: cuotas,
                tea: tea, primerPago: primero, context: modelContext) != nil
        case .convertir(let item), .editar(let item):
            ok = CompraEnCuotasService.aplicar(item, cuotas: cuotas, tea: tea, primerPago: primero,
                                               context: modelContext)
        }
        if ok {
            DS.Haptic.success()
            onSaved()
            dismiss()
        } else {
            DS.Haptic.error()
            errorMessage = Cuotas24Text.editorSaveError
        }
    }
}
