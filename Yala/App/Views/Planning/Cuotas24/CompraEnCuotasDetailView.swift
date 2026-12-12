//
//  CompraEnCuotasDetailView.swift
//  Yala
//
//  El detalle de una compra en cuotas (Cuotas 2.4): el resumen, el calendario de cuotas con la de este mes marcada y
//  «Quitar las cuotas», que devuelve la compra a un gasto normal de la tarjeta.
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
            Text(esParte ? SaldoInicialCuotasText.devolverMensaje : Cuotas24Text.detailRemoveMessage)
        }
        .onAppear(perform: cargar)
    }

    private func contenido(_ item: TransactionItem, terms: CompraEnCuotasLogic.Terminos,
                           plan: CuotasCalculo.Plan) -> some View {
        let moneda = item.currencyCode
        let numeroEsteMes = CompraEnCuotasLogic.numeroDeCuota(terms, enPagoDe: .now, calendar: .current)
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

                Button(role: .destructive) {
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
        if let k = numeroEsteMes, fila.numero == k {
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
