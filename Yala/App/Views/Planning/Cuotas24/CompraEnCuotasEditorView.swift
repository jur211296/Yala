//
//  CompraEnCuotasEditorView.swift
//  Yala
//
//  El formulario de una compra en cuotas (Cuotas 2.4, decisión `registro_cuotas: C`): el mismo desde el chip Cuotas
//  (compra nueva: crea el gasto entero en la fecha de la compra) y desde el gasto («Pasar a cuotas» o «Editar cuotas»,
//  donde la compra ya existe y solo se eligen las cuotas). Desde el 11-dic-2026 (3B y 2A), también desde el chip de
//  cuotas de Nuevo registro y de la Bandeja, ANTES de guardar: `.previa` no escribe nada, devuelve lo elegido y el
//  formulario lo guarda junto con el gasto.
//

import SwiftData
import SwiftUI

struct CompraEnCuotasEditorView: View {
    enum Modo {
        case nueva
        case convertir(TransactionItem)
        case editar(TransactionItem)
        /// Desde el chip del registro, antes de guardar: el gasto aún no existe (o sus cambios no se han guardado).
        case previa(CuotasPrevia)

        var item: TransactionItem? {
            switch self {
            case .nueva, .previa: return nil
            case .convertir(let item), .editar(let item): return item
            }
        }
    }

    /// Lo que el formulario de registro sabe del gasto antes de guardarlo, y a quién devolverle lo elegido.
    struct CuotasPrevia: Identifiable {
        let id = UUID()
        let monto: Double
        let moneda: String
        let fechaCompra: Date
        let tarjeta: Account?
        /// Editando un registro ya guardado: el primer pago cuenta desde hoy, como «Pasar a cuotas».
        let yaGuardada: Bool
        /// El registro ya tiene cuotas guardadas: el título es «Editar cuotas».
        let tieneCuotas: Bool
        let elegidas: CuotasElegidas?
        /// Lo elegido al confirmar; `nil` con «Quitar las cuotas» (vuelve a 1).
        let onListo: (CuotasElegidas?) -> Void
    }

    /// Con qué dato se calcula el interés.
    enum InteresDesde: Hashable { case tea, cuota }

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
    @State private var teaCampo = TeaEditable()
    /// Con intereses (card YAL-400): la persona escribe la TEA o la cuota que cobra el banco; con la cuota, Yala deriva la
    /// TEA (`InteresCuotasLogic.teaDesdeCuota`) y guarda la TEA.
    @State private var interesDesde: InteresDesde = .tea
    @State private var cuotaBancoTexto = ""
    @State private var mesesDeGracia = 0
    @State private var errorMessage: String?
    @State private var cargado = false
    /// «Poner las fechas de la tarjeta» (decisión 4A): el formulario de la cuenta, con la tarjeta.
    @State private var editaFechasDeLaTarjeta = false
    /// Un gasto de un corte que ya cerró (pregunta C, opción B): la primera cuota cuenta desde la compra («Ya iba en
    /// cuotas en el banco», por defecto) o desde hoy («La paso ahora»).
    @State private var base: CompraEnCuotasLogic.BaseDeLaPrimeraCuota = .yaIbaEnCuotas
    /// La base leída de las cuotas YA GUARDADAS («Editar cuotas» y el chip de un registro que ya las tenía, card YAL-389):
    /// sin la pregunta (tarjeta sin fechas, el chip), la primera cuota se sigue calculando sobre ella y guardar sin tocar
    /// la primera cuota no la mueve. `nil` en una compra nueva y al pasar a cuotas.
    @State private var baseCargada: CompraEnCuotasLogic.BaseDeLaPrimeraCuota?
    /// El «hoy» del formulario, fijo al abrirlo: la pregunta y la primera cuota no cambian si se queda abierto a medianoche.
    @State private var hoy = Date.now

    private var calendar: Calendar { .current }

    var body: some View {
        NavigationStack {
            Form {
                if let tipo, case .nueva = modo {
                    YalaFormSection { CuotasAltaTipoPicker(tipo: tipo) }
                }
                if case .nueva = modo { compraSection }
                baseSection
                cuotasSection
                resumenSection
                if case .previa(let previa) = modo, previa.elegidas != nil {
                    YalaFormSection {
                        Button(Cuotas24Text.detailRemove, role: .destructive) {
                            DS.Haptic.selection()
                            previa.onListo(nil)
                            dismiss()
                        }
                        .accessibilityIdentifier("cuotas_editor_remove")
                    }
                }
                if let errorMessage {
                    YalaFormSection { Text(errorMessage).foregroundStyle(Color.hotPink).font(DS.Typography.caption) }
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
        case .previa(let previa):
            if previa.tieneCuotas || previa.elegidas != nil { return Cuotas24Text.editorEditTitle }
            return previa.yaGuardada ? Cuotas24Text.editorConvertTitle : Cuotas24Text.editorInstallments
        }
    }

    // MARK: - Secciones

    private var compraSection: some View {
        YalaFormSection(Cuotas24Text.editorPurchase) {
            TextField(Cuotas24Text.editorDescription, text: $descripcion,
                      prompt: Text(Cuotas24Text.editorDescriptionPlaceholder))
                .accessibilityIdentifier("cuotas_editor_description")
                .onChange(of: descripcion) { _, texto in
                    guard texto.count > CompraEnCuotasLogic.descripcionMaxima else { return }
                    descripcion = String(texto.prefix(CompraEnCuotasLogic.descripcionMaxima))
                }
            TextField(Cuotas24Text.editorAmount, text: $montoTexto, prompt: Text(Cuotas24Text.editorAmount))
                .amountKeyboard()
                .accessibilityIdentifier("cuotas_editor_amount")
            Picker(Cuotas24Text.editorCard, selection: $tarjetaID) {
                ForEach(tarjetas) { card in
                    Text(card.name).tag(Optional(card.persistentModelID))
                }
            }
            .accessibilityIdentifier("cuotas_editor_card")
            DatePicker(Cuotas24Text.editorDate, selection: $fecha,
                       in: CompraEnCuotasLogic.fechasDeCompra(hasta: .now, elegida: fecha, calendar: .current),
                       displayedComponents: .date)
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

    /// «Esta compra es de un corte que ya cerró»: solo al pasar a cuotas o editar un gasto guardado cuyo corte ya cerró.
    /// Dos filas con su primera cuota; la de «Ya iba» dice además por qué cuota va.
    @ViewBuilder
    private var baseSection: some View {
        if preguntaLaBase {
            YalaFormSection {
                filaBase(.yaIbaEnCuotas, titulo: Cuotas24Text.yaIbaBanco, id: "cuotas_editor_base_ya_iba")
                filaBase(.laPasoAhora, titulo: Cuotas24Text.yaIbaAhora, id: "cuotas_editor_base_ahora")
            } header: {
                Text(tarjetaConCorte ? Cuotas24Text.yaIbaHeaderCorte : Cuotas24Text.yaIbaHeaderPago)
                    .accessibilityIdentifier("cuotas_editor_base_header")
            }
        }
    }

    private func filaBase(_ opcion: CompraEnCuotasLogic.BaseDeLaPrimeraCuota, titulo: String, id: String) -> some View {
        let elegida = base == opcion
        let pago = primeraCuota(gracia: mesesDeGracia, base: opcion).pago
        let corridas = opcion == .yaIbaEnCuotas
            ? CompraEnCuotasLogic.cuotasQueYaCorrieron(primerPago: pago, cuotas: cuotas, hoy: hoy, calendar: calendar)
            : 0
        return Button {
            guard !elegida else { return }
            DS.Haptic.selection()
            base = opcion
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.md) {
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(titulo)
                        .foregroundStyle(.primary)
                    Text(Cuotas24Text.yaIbaPrimera(pago, corridas: corridas, de: cuotas))
                        .font(DS.Typography.caption)
                        .foregroundStyle(Color(uiColor: .secondaryLabel))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: DS.Spacing.sm)
                Image(systemName: "checkmark")
                    .font(DS.Typography.body.weight(.semibold))
                    .foregroundStyle(.thAccentText)
                    .opacity(elegida ? 1 : 0)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(elegida ? .isSelected : [])
        .accessibilityIdentifier(id)
    }

    private var cuotasSection: some View {
        YalaFormSection {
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
                interesDesdePicker
                // El pie de la TEA va en su fila, no en el de la sección: ese es siempre la frase del corte (4A).
                switch interesDesde {
                case .tea:
                    VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                        TextField(Cuotas24Text.editorRate, text: $teaCampo.texto, prompt: Text(Cuotas24Text.editorRate))
                            .amountKeyboard()
                            .accessibilityIdentifier("cuotas_editor_rate")
                        Text(teaMuyAlta ? Cuotas24Text.editorRateTooHigh : Cuotas24Text.editorRateFooter)
                            .font(DS.Typography.caption)
                            .foregroundStyle(teaMuyAlta ? Color.hotPink : Color(uiColor: .secondaryLabel))
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("cuotas_editor_rate_footer")
                    }
                case .cuota:
                    VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                        TextField(InteresCuotasText.cuota, text: $cuotaBancoTexto,
                                  prompt: Text(InteresCuotasText.cuota))
                            .amountKeyboard()
                            .accessibilityIdentifier("cuotas_editor_bank_installment")
                        Text(InteresCuotasText.cuotaFooter)
                            .font(DS.Typography.caption)
                            .foregroundStyle(Color(uiColor: .secondaryLabel))
                            .fixedSize(horizontal: false, vertical: true)
                        if let frase = fraseDeLaCuota {
                            Text(frase.texto)
                                .font(DS.Typography.caption)
                                .foregroundStyle(frase.esError ? Color.hotPink : Color(uiColor: .secondaryLabel))
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityIdentifier("cuotas_editor_bank_installment_result")
                        }
                    }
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
            ForEach(0..<opcionesDeGracia, id: \.self) { extra in
                Text(Cuotas24Text.day(primerPago(gracia: extra))).tag(extra)
            }
        }
        .accessibilityIdentifier("cuotas_editor_first_payment")
    }

    /// «TEA | Cuota del banco»: con qué dato se calcula el interés. Segmentado lleva su nombre aparte (un segmentado no
    /// pasa su título a VoiceOver); con texto de accesibilidad, menú, que no corta las etiquetas.
    @ViewBuilder
    private var interesDesdePicker: some View {
        let picker = Picker(InteresCuotasText.desde, selection: $interesDesde) {
            Text(InteresCuotasText.desdeTEA).tag(InteresDesde.tea)
            Text(InteresCuotasText.desdeCuota).tag(InteresDesde.cuota)
        }
        if dynamicTypeSize.isAccessibilitySize {
            picker
                .pickerStyle(.menu)
                .accessibilityIdentifier("cuotas_editor_interest_source")
                .onChange(of: interesDesde) { _, nuevo in llevarElDato(a: nuevo) }
        } else {
            picker
                .pickerStyle(.segmented)
                .accessibilityLabel(InteresCuotasText.desde)
                .accessibilityIdentifier("cuotas_editor_interest_source")
                .onChange(of: interesDesde) { _, nuevo in llevarElDato(a: nuevo) }
        }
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
            YalaFormSection {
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
                    if plan.interesTotal > 0 {
                        Text(InteresCuotasText.seApunta)
                            .accessibilityIdentifier("cuotas_editor_interest_posted_note")
                    }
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
        if case .previa(let previa) = modo { return previa.moneda }
        return modo.item?.currencyCode ?? tarjetaSeleccionada?.currencyCode ?? appPreferences.defaultCurrencyCode.rawValue
    }

    private func dinero(_ valor: Double) -> String {
        appPreferences.currency(valor, currencyCode: moneda, forceFullPrecision: true)
    }

    private var tarjetaSeleccionada: Account? {
        if let item = modo.item { return item.account }
        if case .previa(let previa) = modo { return previa.tarjeta }
        return tarjetas.first { $0.persistentModelID == tarjetaID }
    }

    private var monto: Double {
        if let item = modo.item { return abs(item.amount) }
        if case .previa(let previa) = modo { return abs(previa.monto) }
        return abs(AmountInputHelper.parseDecimal(montoTexto))
    }

    private var tea: Double {
        guard conIntereses else { return 0 }
        switch interesDesde {
        case .tea:
            return teaCampo.fraccion()
        case .cuota:
            if case .tea(let derivada) = desdeCuota { return derivada }
            return 0
        }
    }

    /// Más de 1000 %: como en la web y en un préstamo, no se puede guardar.
    private var teaMuyAlta: Bool { tea > CompraEnCuotasLogic.teaMaxima }

    /// Lo que da la cuota escrita: la TEA, «sin intereses» o por qué no sirve.
    private var desdeCuota: InteresCuotasLogic.DesdeCuota {
        InteresCuotasLogic.teaDesdeCuota(monto: monto, cuota: abs(AmountInputHelper.parseDecimal(cuotaBancoTexto)),
                                         cuotas: cuotas)
    }

    /// Con «Cuota del banco», la cuota escrita no deja calcular el interés: no se puede guardar.
    private var cuotaDelBancoNoSirve: Bool {
        guard conIntereses, interesDesde == .cuota else { return false }
        switch desdeCuota {
        case .tea, .sinIntereses: return false
        case .noAlcanza, .muyAlta, .faltanDatos: return true
        }
    }

    /// La frase bajo la cuota del banco: la TEA que sale, o por qué no sale. Sin cuota escrita, nada.
    private var fraseDeLaCuota: (texto: String, esError: Bool)? {
        let cuota = abs(AmountInputHelper.parseDecimal(cuotaBancoTexto))
        guard cuota.isFinite, cuota > 0 else { return nil }
        switch desdeCuota {
        case .tea(let derivada): return (InteresCuotasText.cuotaEquivale(Cuotas24Text.percent(derivada)), false)
        case .sinIntereses: return (InteresCuotasText.cuotaSinIntereses, false)
        case .noAlcanza: return (InteresCuotasText.cuotaNoAlcanza(cuotas), true)
        case .muyAlta: return (InteresCuotasText.cuotaMuyAlta(cuotas), true)
        case .faltanDatos: return (InteresCuotasText.cuotaSinMonto, true)
        }
    }

    /// Al cambiar de TEA a cuota (o al revés), el dato que ya estaba se pasa al otro campo si el otro está vacío.
    private func llevarElDato(a nuevo: InteresDesde) {
        switch nuevo {
        case .cuota:
            let teaEscrita = teaCampo.fraccion()
            guard cuotaBancoTexto.trimmingCharacters(in: .whitespaces).isEmpty, teaEscrita > 0,
                  let plan = CuotasCalculo.plan(monto: monto, tea: teaEscrita, cuotas: cuotas) else { return }
            cuotaBancoTexto = MontoEditableLocal.texto(plan.cuota)
        case .tea:
            guard teaCampo.estaVacia,
                  case .tea(let derivada) = desdeCuota else { return }
            teaCampo.poner(derivada)
        }
    }

    private var planActual: CuotasCalculo.Plan? {
        guard monto > 0 else { return nil }
        return CuotasCalculo.plan(monto: monto, tea: tea, cuotas: cuotas)
    }

    private var puedeGuardar: Bool {
        if cuotaDelBancoNoSirve || teaMuyAlta { return false }
        // Antes de guardar el monto puede faltar todavía: las cuotas se eligen igual y el resumen sale cuando lo haya.
        if case .previa = modo { return true }
        guard planActual != nil else { return false }
        if case .nueva = modo { return tarjetaSeleccionada != nil && subcategoria != nil }
        return true
    }

    /// El primer pago que toca por el corte de la tarjeta, más los meses de gracia que dio el banco.
    private func primerPago(gracia: Int) -> Date {
        primeraCuota(gracia: gracia).pago
    }

    /// Hoy, más de tres meses de gracia solo salen de lo guardado (una compra de hace un año): el selector los ofrece para
    /// que guardar sin tocar no mueva la primera cuota.
    private var opcionesDeGracia: Int { max(4, mesesDeGracia + 1) }

    /// La tarjeta tiene día de corte y de pago: la pregunta habla del corte; si no, del pago.
    private var tarjetaConCorte: Bool {
        CreditCardStatementLogic.validDay(tarjetaSeleccionada?.creditCardStatementDay) != nil
            && CreditCardStatementLogic.validDay(tarjetaSeleccionada?.creditCardPaymentDay) != nil
    }

    /// Se pregunta «Ya iba en cuotas / La paso ahora» solo desde el gasto («Pasar a cuotas» y «Editar cuotas») y solo
    /// si pasarlo hoy cambia la primera cuota (el corte de la compra ya cerró). El chip del registro no pregunta.
    private var preguntaLaBase: Bool {
        guard let item = modo.item else { return false }
        return CompraEnCuotasLogic.corteDeLaCompraYaCerro(
            fechaCompra: item.date, hoy: hoy, statementDay: tarjetaSeleccionada?.creditCardStatementDay,
            paymentDay: tarjetaSeleccionada?.creditCardPaymentDay, calendar: calendar)
    }

    /// La primera cuota y su frase. En una compra nueva cuenta desde la fecha de la compra; al pasar a cuotas o editar
    /// un gasto ya guardado, también desde hoy (si el corte de la compra ya cerró, el banco factura desde el siguiente),
    /// salvo que ya fuera en cuotas en el banco: entonces, desde la compra.
    private func primeraCuota(gracia: Int, base elegida: CompraEnCuotasLogic.BaseDeLaPrimeraCuota? = nil)
        -> CompraEnCuotasLogic.PrimeraCuota {
        if let item = modo.item, preguntaLaBase {
            return CompraEnCuotasLogic.primeraCuota(
                fechaCompra: item.date, hoy: hoy, base: elegida ?? base,
                statementDay: tarjetaSeleccionada?.creditCardStatementDay,
                paymentDay: tarjetaSeleccionada?.creditCardPaymentDay, mesesDeGracia: gracia, calendar: calendar)
        }
        let fechaCompra: Date
        let yaGuardada: Bool
        switch modo {
        case .nueva:
            fechaCompra = fecha
            yaGuardada = false
        case .previa(let previa):
            // Antes de guardar el gasto (chip de Nuevo registro y la Bandeja): un gasto nuevo factura desde la compra;
            // editar uno guardado, también desde hoy, salvo que sus cuotas ya contaran desde la compra (`baseCargada`).
            fechaCompra = previa.fechaCompra
            yaGuardada = previa.yaGuardada
        case .convertir(let item), .editar(let item):
            fechaCompra = item.date
            yaGuardada = true
        }
        return CompraEnCuotasService.primeraCuota(fechaCompra: fechaCompra, tarjeta: tarjetaSeleccionada,
                                                  mesesDeGracia: gracia, yaGuardada: yaGuardada, base: baseCargada,
                                                  hoy: hoy, calendar: calendar)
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
        if case .previa(let previa) = modo, let elegidas = previa.elegidas {
            cuotas = min(max(elegidas.cuotas, 2), 60)
            conIntereses = elegidas.tea > 0
            if elegidas.tea > 0 { teaCampo.poner(elegidas.tea) }
            // Sin tope (card YAL-389): lo que trae un registro guardado puede pasar de 3 meses, y acotarlo movería la
            // primera cuota al guardar; el selector lo ofrece (`opcionesDeGracia`).
            mesesDeGracia = max(0, elegidas.mesesDeGracia)
            baseCargada = previa.yaGuardada ? elegidas.base : nil
            return
        }
        guard case .editar(let item) = modo,
              let terms = CreditCardReminderScheduler.installmentTerms(of: item) else { return }
        cuotas = min(max(terms.cuotas, 2), 60)
        conIntereses = terms.tea > 0
        // Con la tasa exacta: si la persona no la toca, se guarda la misma y la cuota no se mueve.
        if terms.tea > 0 { teaCampo.poner(terms.tea) }
        // La base y la gracia de lo guardado: antes la gracia solo miraba hacia adelante desde hoy, y una primera cuota
        // anterior (iba en cuotas desde la compra) salía con 0 y al guardar se movía al corte siguiente a hoy.
        let guardada = CompraEnCuotasLogic.baseGuardada(
            primerPago: terms.primerPago, fechaCompra: item.date, hoy: hoy,
            statementDay: tarjetaSeleccionada?.creditCardStatementDay,
            paymentDay: tarjetaSeleccionada?.creditCardPaymentDay, calendar: calendar)
        base = guardada.base
        baseCargada = guardada.base
        // Sin tope: el selector ofrece la gracia que traiga lo guardado (`opcionesDeGracia`), y acotarla movería la
        // primera cuota al guardar.
        mesesDeGracia = guardada.mesesDeGracia
    }

    private func guardar() {
        guard puedeGuardar else { return }
        let primero = primerPago(gracia: mesesDeGracia)
        let ok: Bool
        switch modo {
        case .previa(let previa):
            DS.Haptic.success()
            previa.onListo(CuotasElegidas(cuotas: cuotas, tea: tea, mesesDeGracia: mesesDeGracia, base: baseCargada))
            dismiss()
            return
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
