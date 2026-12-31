//
//  CashFlowMonthDetailView.swift
//  Yala
//
//  Full-width detail view for the selected month in cash flow.
//
//  Auditoría UX 2.2 · lote 18 decidido:
//  - L18-11 (opción C, variante 2): arriba, el mes («octubre de 2026 · Este mes» y «Llevas el 68 % de lo que planeaste
//    gastar») y su resumen en frases —«Este mes te sobran S/ 3,283», «Si sigue así, a fin de diciembre tendrías S/ X»,
//    «Empezaste con S/ 0 · Cambiar»— en lugar del pie «Disponible / Acumulado» con «?» y un lápiz (L18-10).
//  - Lienzo «Una sola Yala»: el resumen es la cifra grande de los heros, «Ingresos» y «Gastos» son títulos de sección
//    de la app con su total en blanco a la derecha, y cada línea es una tarjeta como un presupuesto (2A).
//  - S2 del replanteo (decisiones de Jürgen del 18-nov-2026): una sola historia, «Empezaste con · Entró · Salió · Terminas
//    con» (`FlujoDetalleMesLogica`), en lugar de «Al 30 tendrías», «Este mes te quedaría», «Si sigue así, a fin de…» y
//    «Empezaste con S/ 0 · Cambiar». Y cada categoría agrupa sus líneas (la subcategoría es la fila base) y se pliega.
//

import SwiftData
import SwiftUI

struct CashFlowMonthDetailView: View {
    let month: CashFlowMonth
    @Bindable var viewModel: CashFlowPlanViewModel
    let currencyCode: String
    let transactions: [TransactionItem]
    var onCellDetailDismiss: (() -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var incomeCollapsed = false
    @State private var expenseCollapsed = false
    /// Las categorías plegadas (por su id). Vive en la pantalla: no se guarda.
    @State private var collapsedGroups: Set<PersistentIdentifier> = []
    /// La hoja del «?» de la cifra del mes (hero claro, 2026-11-16).
    @State private var heroInfo: HeroInfoRequest?
    @State private var selectedCellLineID: UUID?
    /// La línea que el menú contextual pidió borrar; el diálogo la confirma o la suelta.
    @State private var pendingDeleteLine: CashFlowLine?
    @State private var showDeleteLineConfirmation = false
    /// La predicción del cierre de cada línea de gasto del mes en curso (lote 1 de «Presupuestos y avisos con IA» 2.4):
    /// se calcula al cambiar el mes, el plan o los movimientos, no en cada pasada del `body`.
    @State private var prediccion: PrediccionGastoEntrada.Flujo?
    /// El cálculo de la predicción en vuelo: otra clave o salir de la pantalla lo cortan.
    @State private var cargaPrediccion: Task<Void, Never>?

    @Environment(\.modelContext) private var modelContext
    @Environment(\.yalaTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(AppPreferences.self) private var appPreferences
    /// Para el pago de las tarjetas del mes (card nmtk): todas, porque qué es línea lo decide `AccountLineLogic` con todas.
    @Query private var accounts: [Account]

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xl) {
            monthTitleRow

            monthSummary
                .coachMarkAnchor("cfTableAvailable")

            incomeSection

            expenseSection

            convertedLimitsNote

            cardPayments

            FlujoParaMetasSeccion(month: month, currencyCode: currencyCode)
        }
        // Plegar Ingresos o Gastos recoge sus filas. Implícita: el `withAnimation` del rótulo no anima dentro de una
        // pestaña (card 8atf; regla de `swiftui-ds.md`).
        .animation(reduceMotion ? nil : .easeInOut(duration: DS.Animation.fast), value: incomeCollapsed)
        .animation(reduceMotion ? nil : .easeInOut(duration: DS.Animation.fast), value: expenseCollapsed)
        .animation(reduceMotion ? nil : .easeInOut(duration: DS.Animation.fast), value: collapsedGroups)
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.bottom, DS.Spacing.lg)
        .modifier(PrediccionGastoCargaDelMes(clave: prediccionKey, cargar: cargarPrediccion))
        .onDisappear {
            cargaPrediccion?.cancel()
            cargaPrediccion = nil
        }
        .sheet(isPresented: Binding(
            get: { selectedCellLineID != nil },
            set: { if !$0 { selectedCellLineID = nil } }
        ), onDismiss: onCellDetailDismiss) {
            if let lineID = selectedCellLineID,
               let lineResult = allLines.first(where: { $0.lineID == lineID }) {
                CashFlowCellDetailSheet(
                    lineResult: lineResult,
                    line: viewModel.line(for: lineID),
                    month: month,
                    currencyCode: currencyCode,
                    transactions: transactions,
                    viewModel: viewModel
                )
            }
        }
        // Alerta y no `confirmationDialog`: dentro del scroll, iOS 26 pinta el diálogo como un globo anclado sin
        // «Cancelar» (medido; regla de `swiftui-ds.md`), y borrar una línea es una decisión sobre datos: la salida
        // de no borrar tiene que verse.
        .alert(
            L10n.CashFlowPlan.deleteLineConfirmation,
            isPresented: $showDeleteLineConfirmation,
            presenting: pendingDeleteLine
        ) { line in
            Button(L10n.Action.delete, role: .destructive) {
                viewModel.removeLine(line)
                pendingDeleteLine = nil
            }
            .accessibilityIdentifier("cashflow_line_delete_confirm")
            Button(L10n.Action.cancel, role: .cancel) {
                pendingDeleteLine = nil
            }
            .accessibilityIdentifier("cashflow_line_delete_cancel")
        }
    }

    // MARK: - El mes (L18-11)

    /// Con texto de accesibilidad el mes, su estado y «Llevas el…» van uno debajo del otro: en una fila el mes se partía
    /// por sílabas («No-viem-bre») y la frase de la derecha quedaba en una columna estrecha (lote 05 de 2.3, zona 36 P5).
    @ViewBuilder
    private var monthTitleRow: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                monthTitle
                monthStatus
                spentShare
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.sm) {
                monthTitle

                monthStatus

                Spacer(minLength: DS.Spacing.sm)

                spentShare
                    .multilineTextAlignment(.trailing)
            }
        }
    }

    private var monthTitle: some View {
        // Título de la pantalla: con mayúscula («Octubre de 2026»); el formato del mes la da en minúscula.
        Text(ComparativeLabelsLogic.capitalizedFirst(
            month.date.formatted(.dateTime.month(.wide).year()), locale: AppLocale.current
        ))
            .font(DS.Typography.headline)
            .foregroundStyle(.primary)
            .accessibilityIdentifier("cashflow_month_title")
    }

    @ViewBuilder
    private var monthStatus: some View {
        if month.isCurrent {
            Text(L10n.CashFlowPlan.thisMonth)
                .font(DS.Typography.captionSmall)
                .fontWeight(.semibold)
                .foregroundStyle(.thOnAccent)
                .padding(.horizontal, DS.Spacing.sm)
                .padding(.vertical, DS.Spacing.xxs)
                .background(Capsule().fill(theme.accent))
        } else {
            Text(month.isPast ? L10n.CashFlowPlan.pastMonth : L10n.CashFlowPlan.futureMonth)
                .font(DS.Typography.captionSmall)
                .foregroundStyle(.secondary)
        }
    }

    /// «Llevas el 68 % de lo que planeaste gastar»; sin plan de gasto, nada. La alineación la pone quien la coloca.
    @ViewBuilder
    private var spentShare: some View {
        if let share = CashFlowMonthSummaryLogic.spentShare(of: month) {
            Text(L10n.UXL18.spentShare(share))
                .font(DS.Typography.captionSmall)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("cashflow_month_spent_share")
        }
    }

    /// «Al 30 de noviembre tendrías» del mes en curso (decisión 30 de 2.3): de ahí sale la línea de qué cuentas suman
    /// hoy. La cifra es la de la historia del mes, que el motor calcula igual que el Panel.
    private var currentMonthEnd: MonthEndBalanceLogic.Result? {
        month.isCurrent ? viewModel.monthEnd : nil
    }

    private var historia: FlujoDetalleMesLogica.Historia { FlujoDetalleMesLogica.historia(month) }

    /// La cifra grande del mes —con cuánto terminas— y debajo la historia que la explica: empezaste, entró, salió. Sin
    /// cuentas que sumen, la cifra es lo que queda (o falta) ese mes, como antes.
    private var monthSummary: some View {
        let historia = historia
        let label = historia.terminas != nil
            ? L10n.FlujoDetalleMes.terminas(historia.tiempo)
            : CashFlowMonthSummaryLogic.netLabel(for: month)
        // El hero claro (2026-11-16): el rótulo con su «?» y la cifra pegada a él, sin el aire de antes.
        return HeroClaroHeader {
            HeroHeaderLabel(text: label)
            HeroInfoButton(identifier: "cashflow_hero_info") {
                heroInfo = HeroInfoRequest(
                    topic: HeroClaroLogic.cashFlowTopic(
                        isCurrentMonth: month.isCurrent, hasMonthEnd: month.isCurrent && historia.terminas != nil
                    ),
                    figureLabel: label,
                    isClosedPeriod: month.isPast
                )
            }
        } period: {
            EmptyView()
        } figure: {
            if let terminas = historia.terminas {
                AmountText(
                    value: terminas,
                    currencyCode: currencyCode,
                    font: DS.Typography.panelHeroAmount,
                    secondaryFont: DS.Typography.panelHeroAmountSecondary,
                    isEstimate: historia.esEstimada
                )
                .accessibilityIdentifier("cashflow_month_end_closing")
            } else {
                AmountText(
                    value: abs(month.netFlow),
                    currencyCode: currencyCode,
                    font: DS.Typography.panelHeroAmount,
                    secondaryFont: DS.Typography.panelHeroAmountSecondary,
                    isEstimate: historia.esEstimada
                )
                .accessibilityIdentifier("cashflow_month_net")
            }
        } detail: {
            FlujoDetalleMesHistoriaView(historia: historia, currencyCode: currencyCode)

            if let end = currentMonthEnd, historia.terminas != nil {
                Text(L10n.ProjectedFlow.source(end.source))
                    .font(DS.Typography.captionSmall)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .heroInfoSheet($heroInfo, currencyCode: currencyCode)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("cashflow_month_summary")
    }

    // MARK: - Secciones

    private var incomeSection: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            sectionHeader(
                title: L10n.CashFlowPlan.incomeSection,
                total: month.totalIncome,
                isCollapsed: $incomeCollapsed
            )

            if !incomeCollapsed {
                groupedLines(month.incomeLines, groups: month.incomeGroups)
                loanRows(.lePreste, dated: true)
                uncategorizedRow(
                    result: month.otherIncome,
                    label: L10n.CashFlowPlan.otherIncomeLabel,
                    identifier: "cashflow_others_income_row",
                    action: { viewModel.showOthersIncomeBreakdown = true }
                )
                loanRows(.lePreste, dated: false)
                addLineButton(isIncome: true)
            }
        }
    }

    private var expenseSection: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            sectionHeader(
                title: L10n.CashFlowPlan.expenseSection,
                total: month.totalExpense,
                isCollapsed: $expenseCollapsed
            )
            .coachMarkAnchor("cfTableCell")

            if !expenseCollapsed {
                if month.isCurrent, case .sinHistoria(let desde)? = prediccionSinHistoria {
                    PrediccionGastoAvisoSinHistoria(desde: desde)
                }
                groupedLines(month.expenseLines, groups: month.expenseGroups)
                loanRows(.mePresto, dated: true)
                uncategorizedRow(
                    result: month.otherExpenses,
                    label: L10n.CashFlowPlan.otherExpensesLabel,
                    identifier: "cashflow_others_expense_row",
                    action: { viewModel.showOthersBreakdown = true }
                )
                loanRows(.mePresto, dated: false)
                addLineButton(isIncome: false)
                    .coachMarkAnchor("cfTableAdd")
            }
        }
    }

    // MARK: - Préstamos con personas (YAL-126)

    /// Lo que falta devolver de cada préstamo, en su lado: con fecha, tras las líneas; sin ella, al final y en gris.
    private func loanRows(_ sentido: PrestamosLogic.Sentido, dated: Bool) -> some View {
        ForEach(month.prestamos.filter { $0.sentido == sentido && $0.cuenta == dated }) { fila in
            CashFlowLoanRow(fila: fila, currencyCode: currencyCode)
        }
    }

    // MARK: - Límites en otra moneda (encargo del 2026-11-20)

    /// «Incluye 2 límites en USD convertidos al promedio de noviembre (3.70).» bajo las líneas del mes.
    @ViewBuilder
    private var convertedLimitsNote: some View {
        let convertidas = (month.incomeLines + month.expenseLines).compactMap { $0.limitBreakdown }
            .filter { !$0.monedasExtranjeras.isEmpty }
        if !convertidas.isEmpty {
            let monedas = convertidas.reduce(into: Set<String>()) { $0.formUnion($1.monedasExtranjeras) }
            let unica = monedas.count == 1 ? monedas.first : nil
            // Con una sola moneda, su tasa del mes (todas las líneas usan la misma).
            let tasa = unica != nil ? convertidas.lazy.compactMap(\.tasa).first : nil
            let futuro = !month.isPast && !month.isCurrent
            HStack(alignment: .top, spacing: DS.Spacing.sm) {
                Image(systemName: "arrow.left.arrow.right")
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Text(L10n.FlujoDetalleLinea.resumenConvertidos(
                    cuantos: convertidas.count, moneda: unica,
                    mes: CashFlowMonthSummaryLogic.monthInSentence(month.date),
                    tasa: tasa.map { FlujoMonedaTexto.tasa($0) }, futuro: futuro
                ))
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(DS.Spacing.md)
            .background(
                RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous)
                    .fill(Color.secondary.opacity(0.1))
            )
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("cashflow_month_converted_note")
        }
    }

    // MARK: - Pago de tarjetas (D4-A)

    /// El pago de lo facturado de cada tarjeta cuya fecha de pago cae en este mes. Informa, no suma.
    @ViewBuilder
    private var cardPayments: some View {
        let payments = CreditCardStatementSummary.payments(
            accounts: accounts, inMonthOf: month.date, now: .now, calendar: .current)
        if !payments.isEmpty {
            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                ForEach(payments, id: \.accountID) { card in
                    CashFlowCardPaymentRow(card: card)
                }
            }
        }
    }

    // MARK: - Líneas por categoría

    /// Cada categoría agrupa sus líneas y se pliega; las líneas sin categoría van después (ajuste obligatorio de Jürgen
    /// del 18-nov-2026: la subcategoría es la fila base, la categoría su suma).
    @ViewBuilder
    private func groupedLines(_ lines: [CashFlowLineResult], groups: [CashFlowCategoryGroup]) -> some View {
        let tabla = FlujoDetalleMesLogica.tabla(lineas: lines, grupos: groups)
        ForEach(tabla.grupos) { grupo in
            let category = groupCategory(grupo)
            FlujoDetalleMesGrupoView(
                grupo: grupo,
                iconName: category?.iconName,
                colorHex: category?.colorHex,
                currencyCode: currencyCode,
                isCollapsed: collapsedGroups.contains(grupo.id),
                onToggle: { toggleGroup(grupo.id) }
            ) { lineResult in
                lineRow(lineResult)
            }
        }
        lineRows(for: tabla.sueltas)
    }

    /// La categoría del grupo, para su icono: la de cualquiera de sus líneas.
    private func groupCategory(_ grupo: FlujoDetalleMesLogica.Grupo) -> Category? {
        for lineResult in grupo.lineas {
            guard let line = viewModel.line(for: lineResult.lineID) else { continue }
            if let category = line.category ?? line.subcategory?.category { return category }
        }
        return nil
    }

    private func toggleGroup(_ id: PersistentIdentifier) {
        if collapsedGroups.contains(id) {
            collapsedGroups.remove(id)
        } else {
            collapsedGroups.insert(id)
        }
    }

    // MARK: - Line Rows

    @ViewBuilder
    private func lineRows(for lines: [CashFlowLineResult]) -> some View {
        ForEach(lines, id: \.lineID) { lineResult in
            lineRow(lineResult)
        }
    }

    private func lineRow(_ lineResult: CashFlowLineResult) -> some View {
        let line = viewModel.line(for: lineResult.lineID)
        return CashFlowDetailLineRow(
                lineResult: lineResult,
                line: line,
                month: month,
                currencyCode: currencyCode,
                prediccion: prediccion.flatMap {
                    PrediccionGastoEntrada.resultado(
                        linea: lineResult, esMesEnCurso: month.isCurrent, flujo: $0, now: .now, calendar: .current
                    )
                },
                onTapLine: {
                    selectedCellLineID = lineResult.lineID
                },
                onDeleteLine: line.map { l in
                    {
                        pendingDeleteLine = l
                        showDeleteLineConfirmation = true
                    }
                }
            )
    }

    // MARK: - Predicción del cierre (lote 1 de «Presupuestos y avisos con IA» 2.4)

    /// Lo que cambia la predicción: el mes, el plan y los movimientos.
    private var prediccionKey: String {
        "\(month.monthKey)|\(month.isCurrent)|\(viewModel.planRevision)|\(transactions.count)"
            + "|\(month.expenseLines.map { "\($0.lineID)\($0.realAmount ?? 0)" }.joined())"
    }

    /// Sin un mes completo de historia, el aviso «Desde el 1 de enero…» (lo mismo para todas las líneas).
    private var prediccionSinHistoria: PrediccionGasto.Resultado? {
        guard let prediccion else { return nil }
        let resultado = PrediccionGasto.predecir(
            gastado: 0, historia: [], primerMes: prediccion.primerMes, hoy: .now, calendar: .current
        )
        if case .sinHistoria = resultado { return resultado }
        return nil
    }

    /// Solo el mes en curso: los demás no predicen. La tabla se pinta primero y la predicción llega después, por tramos
    /// (YAL-913): de una vez ocupaba el hilo principal 60-80 ms mientras la pantalla entraba.
    private func cargarPrediccion() {
        cargaPrediccion?.cancel()
        cargaPrediccion = nil
        guard month.isCurrent, viewModel.plan != nil else {
            prediccion = nil
            return
        }
        // Entre un tramo y otro puede cambiar el almacén (cierre de sesión): atado, el cálculo se corta.
        var atado = BoundStoreContext()
        atado.bind(modelContext)
        let almacen = atado
        cargaPrediccion = Task { @MainActor in
            do {
                try await Task.sleep(for: RefrescoTrasPintar.espera)
                guard let context = almacen.liveContext, let plan = viewModel.plan else { return }
                prediccion = try await PrediccionGastoEntrada.flujoPorTramos(
                    lineasPlan: plan.lines ?? [], accounts: accounts, historia: transactions,
                    includeGroups: appPreferences.includeGroupsInPanelTotal, currencyCode: currencyCode,
                    converter: CurrencyConverter.shared, now: .now, calendar: .current,
                    cesion: CesionDelHilo { almacen.liveContext != nil },
                    ajuste: { GroupBridgeStatsAdjustment.build(from: $0, context: context) }
                )
            } catch {
                // Cortado: otra clave, la pantalla se fue o cambió el almacén. Lo que se veía se queda.
                return
            }
        }
    }

    // MARK: - Uncategorized Row

    @ViewBuilder
    private func uncategorizedRow(
        result: CashFlowOtherResult?, label: String, identifier: String, action: @escaping () -> Void
    ) -> some View {
        // En un mes que viene, con plan, la fila se ve también en 0 (19-nov-2026): la hoja dice que no hay fijos fuera
        // del plan y deja volver a encender una partida apagada en «Considerar a futuro».
        if let result, result.plannedAmount > 0 || result.isFixedOnly {
            Button(action: action) {
                HStack(spacing: DS.Spacing.md) {
                    Image(systemName: "ellipsis")
                        .font(DS.Typography.label)
                        .foregroundStyle(.secondary)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(DS.Semantic.neutralBackground))
                    AdaptiveRowStack(spacing: DS.Spacing.md, stackedSpacing: DS.Spacing.xxs) {
                        Text(label)
                            .font(DS.Typography.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    } trailing: {
                        let figures = CashFlowOthersRowLogic.figures(for: result, monthIsCurrent: month.isCurrent)
                        VStack(alignment: dynamicTypeSize.isAccessibilitySize ? .leading : .trailing,
                               spacing: DS.Spacing.xxs) {
                            AmountText(
                                value: figures.shown,
                                currencyCode: currencyCode,
                                font: DS.Typography.headline.monospacedDigit(),
                                tint: .secondary
                            )
                            // Mes en curso: lo que falta, que el total de la sección ya suma (card «"Ingresos no
                            // considerados" del mes en curso enseña S/ 0 con un fijo por llegar», 28-nov-2026).
                            if let left = figures.left {
                                // Sin «≈»: esa marca es de una cifra convertida a una tasa aproximada, no de lo que falta.
                                Text(L10n.UXL18.othersLeft(appPreferences.currency(left, currencyCode: currencyCode)))
                                .font(DS.Typography.captionSmall)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                                .accessibilityIdentifier("\(identifier)_left")
                            }
                        }
                        .layoutPriority(1)
                    }
                    Image(systemName: "chevron.right")
                        .font(DS.Typography.caption)
                        .foregroundStyle(.tertiary)
                }
                .padding(DS.Spacing.lg)
                .contentShape(Rectangle())
                .solidCard(radius: DS.Radius.md)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(identifier)
        }
    }

    // MARK: - Section Header

    /// Título de sección de la app (sin mayúsculas) con su total en blanco a la derecha; tocarlo pliega la sección.
    private func sectionHeader(title: String, total: Double, isCollapsed: Binding<Bool>) -> some View {
        Button {
            // Lo anima la implícita de `incomeCollapsed` / `expenseCollapsed` (card oxyr).
            isCollapsed.wrappedValue.toggle()
        } label: {
            let titleText = Text(title)
                .font(DS.Typography.title3.weight(.bold))
                .foregroundStyle(.primary)
            let totalText = AmountText(
                value: total,
                currencyCode: currencyCode,
                font: DS.Typography.headline.monospacedDigit()
            )
            let chevron = Image(systemName: isCollapsed.wrappedValue ? "chevron.down" : "chevron.up")
                .font(DS.Typography.label)
                .fontWeight(.semibold)
                .foregroundStyle(Color.primary)
                .frame(width: DS.Panel.headerAccessorySize, height: DS.Panel.headerAccessorySize)
                .glassEffect(.regular.interactive(), in: Circle())
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    // Texto al máximo en el SE: el título partía con guion («In-gre-») y el total se cortaba. El total
                    // baja a su propia línea, entero.
                    VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                        HStack(spacing: DS.Spacing.sm) {
                            titleText
                            Spacer(minLength: DS.Spacing.sm)
                            chevron
                        }
                        totalText
                    }
                } else {
                    HStack(spacing: DS.Spacing.sm) {
                        titleText
                        Spacer()
                        totalText
                        chevron
                    }
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isHeader)
    }

    // MARK: - Add Line Button

    private var allLines: [CashFlowLineResult] {
        month.incomeLines + month.expenseLines
    }

    private func addLineButton(isIncome: Bool) -> some View {
        Button {
            viewModel.addLineIsIncome = isIncome
            viewModel.showAddLine = true
        } label: {
            HStack(spacing: DS.Spacing.sm) {
                Image(systemName: "plus.circle")
                    .font(DS.Typography.subheadline)
                Text(L10n.CashFlowPlan.addLine)
                    .font(DS.Typography.subheadline.weight(.semibold))
            }
            .foregroundStyle(theme.accentText)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, DS.Spacing.xs)
            .padding(.vertical, DS.Spacing.sm)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(isIncome ? "cashflow_add_line_income" : "cashflow_add_line_expense")
    }
}

/// Las cifras de la fila «Ingresos/Gastos no considerados». Lo real del mes y, en el mes en curso, lo que falta: el total
/// de la sección suma lo esperado (lo real más lo que falta), así que con un ingreso fijo por llegar la fila decía «S/ 0»
/// mientras el total ya lo contaba. Ahora dice «S/ 0 · Faltan S/ 3,000».
enum CashFlowOthersRowLogic {
    struct Figures: Equatable {
        /// La cifra de la fila: lo real en un mes con movimientos; lo esperado en uno que viene.
        let shown: Double
        /// Lo que falta en el mes en curso, si falta algo.
        let left: Double?
    }

    static func figures(for result: CashFlowOtherResult, monthIsCurrent: Bool) -> Figures {
        figures(real: result.realAmount, planned: result.plannedAmount, left: result.leftAmount,
                monthIsCurrent: monthIsCurrent)
    }

    static func figures(real: Double?, planned: Double, left: Double, monthIsCurrent: Bool) -> Figures {
        guard let real else { return Figures(shown: planned, left: nil) }
        let falta = monthIsCurrent && left > 0.005 ? left : nil
        return Figures(shown: real, left: falta)
    }
}
