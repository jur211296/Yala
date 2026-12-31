//
//  CompraEnCuotasDetailView.swift
//  Yala
//
//  El detalle de una compra en cuotas (Cuotas 2.4): el resumen, el calendario de cuotas con la de este mes marcada,
//  «Adelantar cuotas» (card YAL-598: paga hoy el capital de las últimas y el plan termina antes) y «Quitar las cuotas»,
//  que devuelve la compra a un gasto normal de la tarjeta.
//

import SwiftData
import SwiftUI

struct CompraEnCuotasDetailView: View {
    @Environment(\.yalaTheme) private var theme
    let record: PersistentIdentifier

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var appPreferences

    @State private var item: TransactionItem?
    @State private var showsEditor = false
    @State private var asksRemove = false
    /// «Quedan 9 cuotas por S/ 4,500.00…», copiado al abrir la pregunta: al quitarlas ya no queda nada que contar.
    @State private var removeImpact: String?
    @State private var showsPrepay = false

    var body: some View {
        Group {
            if let item, !item.isDeleted, item.modelContext != nil,
               let terms = CreditCardReminderScheduler.installmentTerms(of: item), let plan = terms.plan {
                contenido(item, terms: terms, plan: plan)
            } else {
                ContentUnavailableView(Cuotas24Text.emptyTitle, systemImage: "creditcard")
            }
        }
        .yalaScreenBackground(.panel)
        .navigationTitle(Cuotas24Text.detailTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if item != nil {
                ToolbarItem(placement: .topBarTrailing) {
                    YalaToolbarTextButton(Cuotas24Text.detailEdit) { showsEditor = true }
                        .accessibilityIdentifier("cuotas_detail_edit")
                }
            }
        }
        .sheet(isPresented: $showsEditor, onDismiss: alCerrarElEditor) {
            // Una parte del saldo inicial (card YAL-399) se edita con lo suyo: el editor de compras calcularía la
            // primera cuota desde la fecha del saldo inicial.
            // Tras «Devolver» la parte está borrada mientras la hoja se cierra: no se monta nada que la lea.
            if let item, !item.isDeleted, item.modelContext != nil {
                if esParte {
                    SaldoInicialEnCuotasView(modo: .editar(item))
                } else {
                    CompraEnCuotasEditorView(modo: .editar(item))
                }
            }
        }
        .alert(esParte ? SaldoInicialCuotasText.devolverTitulo : Cuotas24Text.detailRemoveTitle,
               isPresented: $asksRemove) {
            Button(esParte ? SaldoInicialCuotasText.devolver : Cuotas24Text.detailRemoveConfirm, role: .destructive,
                   action: quitar)
            Button(L10n.Action.cancel, role: .cancel) {}
        } message: {
            Text(esParte ? SaldoInicialCuotasText.devolverMensaje
                 : [removeImpact, Cuotas24Text.detailRemoveMessage].compactMap(\.self).joined(separator: "\n"))
        }
        .sheet(isPresented: $showsPrepay, onDismiss: cargar) {
            if let item, !item.isDeleted, item.modelContext != nil {
                AdelantarCuotasSheet(item: item)
            }
        }
        .onAppear(perform: cargar)
    }

    private func contenido(_ item: TransactionItem, terms: CompraEnCuotasLogic.Terminos,
                           plan: CuotasCalculo.Plan) -> some View {
        let moneda = item.currencyCode
        let numeroEsteMes = CompraEnCuotasLogic.numeroDeCuota(terms, enPagoDe: .now, calendar: .current)
        // Una parte del saldo inicial no se adelanta desde aquí: se devuelve o se edita con lo suyo.
        let puedeAdelantar = !esParte
            && CompraEnCuotasService.pendientesDeAdelantar(item, context: modelContext) > 0
        return ScrollView {
            VStack(alignment: .leading, spacing: DS.Spacing.xl) {
                VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                    Text(CuotasTitulo.titulo(of: item))
                        .font(DS.Typography.headline)
                    AmountText(value: terms.monto, currencyCode: moneda, font: DS.Typography.panelHeroAmount)
                    Text([item.account?.name, Cuotas24Text.day(item.date),
                          terms.tea > 0 ? Cuotas24Text.detailRate(Cuotas24Text.percent(terms.tea))
                                        : Cuotas24Text.detailNoInterest]
                        .compactMap { $0 }.joined(separator: " · "))
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)

                SectionBox(title: Cuotas24Text.editorSummary) {
                    filaResumen(Cuotas24Text.editorSummaryInstallment, plan.cuota, moneda)
                    if plan.interesTotal > 0 {
                        Divider()
                        filaResumen(Cuotas24Text.editorSummaryInterest, plan.interesTotal, moneda)
                    }
                    Divider()
                    filaResumen(Cuotas24Text.editorSummaryTotal, plan.totalPagado, moneda)
                    if terms.cuotasAdelantadas > 0 {
                        Divider()
                        filaResumen(Cuotas24Text.detailPrepaidAmount, CompraEnCuotasLogic.montoAdelantado(terms),
                                    moneda)
                    }
                }

                SectionBox(title: Cuotas24Text.detailSchedule) {
                    ForEach(plan.filas, id: \.numero) { fila in
                        filaCalendario(fila, terms: terms, numeroEsteMes: numeroEsteMes, moneda: moneda)
                        if fila.numero != plan.filas.count { Divider() }
                    }
                }
                .accessibilityIdentifier("cuotas_detail_schedule")

                if terms.tea > 0 {
                    Text(Cuotas24Text.detailInterestNote)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                }

                if puedeAdelantar {
                    Button {
                        showsPrepay = true
                    } label: {
                        Text(Cuotas24Text.detailPrepay)
                            .frame(maxWidth: .infinity)
                            .padding(DS.Spacing.md)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.thAccentText)
                    .solidCard()
                    .accessibilityIdentifier("cuotas_detail_prepay")
                }

                Button(role: .destructive) {
                    removeImpact = CompraEnCuotasLogic.quedanAlQuitar(terms, hoy: .now, calendar: .current).map {
                        Cuotas24Text.detailRemoveImpact(
                            cuotas: $0.cuotas,
                            monto: appPreferences.currency($0.monto, currencyCode: moneda, forceFullPrecision: true))
                    }
                    asksRemove = true
                } label: {
                    Text(esParte ? SaldoInicialCuotasText.devolver : Cuotas24Text.detailRemove)
                        .frame(maxWidth: .infinity)
                        .padding(DS.Spacing.md)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.hotPink)
                .solidCard()
                .accessibilityIdentifier("cuotas_detail_remove")
            }
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.vertical, DS.Spacing.md)
            .readableColumn()
        }
    }

    private func filaResumen(_ titulo: String, _ valor: Double, _ moneda: String) -> some View {
        AdaptiveRowStack {
            Text(titulo)
        } trailing: {
            Text(appPreferences.currency(valor, currencyCode: moneda, forceFullPrecision: true)).monospacedDigit()
        }
        .padding(DS.Spacing.md)
        .accessibilityElement(children: .combine)
    }

    private func filaCalendario(_ fila: CuotasCalculo.Fila, terms: CompraEnCuotasLogic.Terminos,
                                numeroEsteMes: Int?, moneda: String) -> some View {
        let fecha = CuotasCalculo.fecha(cuota: fila.numero, primera: terms.primerPago, calendar: .current)
        let estado: String
        if terms.esAdelantada(fila.numero) {
            estado = Cuotas24Text.detailPrepaid
        } else if let k = numeroEsteMes, fila.numero == k {
            estado = Cuotas24Text.detailThisMonth
        } else if fecha < Calendar.current.startOfDay(for: .now) {
            estado = Cuotas24Text.detailPaid
        } else {
            estado = Cuotas24Text.detailUpcoming
        }
        return AdaptiveRowStack {
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(Cuotas24Text.rowProgress(fila.numero, terms.cuotas))
                    .font(DS.Typography.label)
                Text(Cuotas24Text.day(fecha) + " · " + estado)
                    .font(DS.Typography.captionSmall)
                    .foregroundStyle(.secondary)
            }
        } trailing: {
            Text(appPreferences.currency(fila.cuota, currencyCode: moneda, forceFullPrecision: true))
                .font(DS.Typography.label)
                .monospacedDigit()
        }
        .padding(DS.Spacing.md)
        .background(numeroEsteMes == fila.numero ? theme.accent.opacity(0.08) : Color.clear)
        .accessibilityElement(children: .combine)
    }

    /// Si el editor devolvió la parte al saldo inicial, ya no hay compra que enseñar: se vuelve a la lista.
    private func alCerrarElEditor() {
        let habia = item != nil
        cargar()
        if habia, item == nil { dismiss() }
    }

    private func cargar() {
        // «Devolver al saldo inicial» desde el editor borra la parte: no se lee un modelo borrado.
        guard let model = modelContext.registeredModel(for: record) as TransactionItem? ?? fetch(),
              !model.isDeleted, model.modelContext != nil else {
            item = nil
            return
        }
        item = model.installmentCount == nil ? nil : model
    }

    private func fetch() -> TransactionItem? {
        let id = record
        var descriptor = FetchDescriptor<TransactionItem>(predicate: #Predicate { $0.persistentModelID == id })
        descriptor.fetchLimit = 1
        do {
            return try modelContext.fetch(descriptor).first
        } catch {
            #if DEBUG
            print("CompraEnCuotasDetailView: Error: \(error)")
            #endif
            return nil
        }
    }

    /// Una parte del saldo inicial pasada a cuotas, no una compra.
    private var esParte: Bool {
        guard let item, !item.isDeleted, item.modelContext != nil else { return false }
        return SaldoInicialEnCuotasService.esParte(item)
    }

    private func quitar() {
        guard let item else { return }
        let hecho = esParte ? SaldoInicialEnCuotasService.devolver(item, context: modelContext)
                            : CompraEnCuotasService.quitar(item, context: modelContext)
        if hecho {
            DS.Haptic.warning()
            dismiss()
        }
    }
}

// MARK: - Adelantar cuotas (card YAL-598)

/// La hoja de «Adelantar cuotas»: elige cuántas de las que faltan (1…pendientes), ve lo que paga hoy, el interés que se
/// ahorra y cómo queda el calendario, y confirma. El cálculo es de `CompraEnCuotasLogic.adelanto` y la escritura de
/// `CompraEnCuotasService.adelantar`, que vuelve a validar el número antes de guardar.
private struct AdelantarCuotasSheet: View {
    let item: TransactionItem

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var cuotas = 1
    @State private var referencia: Date?
    @State private var selectedDetent: PresentationDetent = .medium
    @State private var fallo = false

    var body: some View {
        NavigationStack {
            Group {
                if !item.isDeleted, item.modelContext != nil,
                   let terms = CreditCardReminderScheduler.installmentTerms(of: item), let referencia,
                   let adelanto = CompraEnCuotasLogic.adelanto(terms, cuotas: cuotas, referencia: referencia,
                                                               calendar: .current) {
                    contenido(terms: terms, adelanto: adelanto, referencia: referencia)
                } else {
                    Color.clear
                }
            }
            .navigationTitle(Cuotas24Text.detailPrepay)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    YalaToolbarTextButton(L10n.Action.cancel) { dismiss() }
                        .accessibilityIdentifier("cuotas_prepay_cancel")
                }
            }
            .safeAreaBar(edge: .bottom, spacing: DS.Spacing.sm) {
                YalaPrimaryButton(Cuotas24Text.prepayConfirm, isDisabled: referencia == nil, action: confirmar)
                    .padding(.horizontal, DS.Spacing.lg)
                    .padding(.bottom, DS.Spacing.sm)
                    .accessibilityIdentifier("cuotas_prepay_confirm")
            }
            .yalaScreenBackground(selectedDetent == .large ? .subtle : .transparent)
        }
        .yalaSheetDetents([.medium, .large], selection: $selectedDetent)
        .alert(Cuotas24Text.prepayError, isPresented: $fallo) {
            Button(L10n.Common.ok, role: .cancel) {}
        }
        .onAppear(perform: prepararReferencia)
    }

    private func contenido(terms: CompraEnCuotasLogic.Terminos, adelanto: CompraEnCuotasLogic.Adelanto,
                           referencia: Date) -> some View {
        let moneda = item.currencyCode
        let maximo = max(1, CompraEnCuotasLogic.pendientes(terms, referencia: referencia, calendar: .current))
        return ScrollView {
            VStack(alignment: .leading, spacing: DS.Spacing.lg) {
                Text(Cuotas24Text.prepayIntro)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                VStack(spacing: DS.Spacing.none) {
                    Stepper(value: $cuotas, in: 1...maximo) {
                        AdaptiveRowStack {
                            Text(Cuotas24Text.prepayCount)
                        } trailing: {
                            Text(cuotas, format: .number).monospacedDigit()
                                .foregroundStyle(Color(uiColor: .secondaryLabel))
                        }
                    }
                    .onChange(of: cuotas) { DS.Haptic.selection() }
                    .padding(DS.Spacing.md)
                    .accessibilityIdentifier("cuotas_prepay_count")
                    Divider()
                    fila(Cuotas24Text.prepayPayNow,
                         appPreferences.currency(adelanto.pagasAhora, currencyCode: moneda, forceFullPrecision: true),
                         id: "cuotas_prepay_pay_now")
                    if adelanto.interesAhorrado > 0 {
                        Divider()
                        fila(Cuotas24Text.prepayInterestSaved,
                             appPreferences.currency(adelanto.interesAhorrado, currencyCode: moneda,
                                                     forceFullPrecision: true),
                             id: "cuotas_prepay_interest_saved")
                    }
                    Divider()
                    fila(Cuotas24Text.prepayLeft, "\(adelanto.quedan)", id: "cuotas_prepay_left")
                    if let nuevaUltima = adelanto.nuevaUltima {
                        Divider()
                        fila(Cuotas24Text.prepayNewLast, Cuotas24Text.day(nuevaUltima), id: "cuotas_prepay_new_last")
                    }
                }
                .solidCard()

                Text(adelanto.nuevaUltima == nil
                     ? Cuotas24Text.prepaySettles + " " + Cuotas24Text.prepayBilled
                     : Cuotas24Text.prepayBilled)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.vertical, DS.Spacing.md)
            .readableColumn()
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private func fila(_ titulo: String, _ valor: String, id: String) -> some View {
        AdaptiveRowStack {
            Text(titulo)
        } trailing: {
            Text(valor)
                .monospacedDigit()
                .contentTransition(.numericText())
                .dsAnimation(DS.Animation.number, value: valor, reduceMotion: reduceMotion)
        }
        .padding(DS.Spacing.md)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(id)
    }

    /// La referencia lee las cuentas (la principal de una línea): una vez al abrir, no en cada toque del selector.
    private func prepararReferencia() {
        guard referencia == nil, !item.isDeleted, item.modelContext != nil else { return }
        referencia = CompraEnCuotasService.referenciaDeAdelanto(item, context: modelContext)
    }

    private func confirmar() {
        guard !item.isDeleted, item.modelContext != nil else { return }
        if CompraEnCuotasService.adelantar(item, cuotas: cuotas, context: modelContext) {
            DS.Haptic.success()
            dismiss()
        } else {
            DS.Haptic.error()
            fallo = true
        }
    }
}
