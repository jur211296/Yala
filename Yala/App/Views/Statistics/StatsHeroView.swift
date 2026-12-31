//
//  StatsHeroView.swift
//  Yala
//
//  El hero de las cuatro pestañas de Estadísticas y de Registros (decisión de Jürgen del 20-nov-2026, «hero limpio»):
//  rótulo con su «?», la píldora del período, la cifra grande y debajo ingresos y gastos con sus flechas. Nada más: sin
//  «Ingresos»/«Gastos» escritos encima de cada monto (las flechas ya lo dicen) y sin la línea de abajo («X registros ·
//  Sigue así», «X categorías», la variación del neto).
//
//  Antes cada pestaña montaba su hero y Distribución tenía uno distinto, sin flechas. Uno solo para las cuatro es lo que
//  las deja iguales al deslizar entre ellas: misma tipografía, mismo aire y misma altura.
//
//  La cifra grande es la que eligió la persona para toda la app (`CifraGrande`, YAL-24; de fábrica «Tu saldo hoy»), con el
//  mismo cálculo que el Panel (`StatsMoneyTodayLogic`), salvo en los estados de un solo lado
//  (gasto, ingreso o total), que pone la pestaña. El hero la calcula él mismo cuando cambia algo de lo que depende,
//  como `PanelHeroSection`: no en cada repintado, porque recorre todos los movimientos.
//

import SwiftData
import SwiftUI

/// Ingresos y gastos del período, bajo la cifra.
struct StatsHeroFlow: Equatable {
    var income: Double
    var expense: Double
    var incomeIsApproximate = false
    var expenseIsApproximate = false
    /// La marca de ingresos menos gastos («Te queda»): se mide contra el neto, no es la suma de las dos de arriba.
    var netIsApproximate = false
    var incomeVariation: Double?
    var expenseVariation: Double?
}

extension StatsHeroFlow {
    /// Ingresos y gastos del resumen del período, con su variación: los de Resumen, Tendencias y Distribución.
    init(_ summary: PeriodSummary) {
        self.init(
            income: summary.totalIncome,
            expense: summary.totalExpense,
            incomeIsApproximate: summary.incomeAmountsAreApproximate,
            expenseIsApproximate: summary.expenseAmountsAreApproximate,
            netIsApproximate: summary.amountsAreApproximate,
            incomeVariation: summary.incomeVariation,
            expenseVariation: summary.expenseVariation
        )
    }
}

/// Las flechas que filtran (Registros): tocar una deja solo ese lado, y la otra se atenúa.
struct StatsHeroNatureFilter {
    let selected: Set<TransactionNature>
    let toggle: (TransactionNature) -> Void
}

extension EnvironmentValues {
    /// «Tu dinero hoy» ya calculado en este contenedor de Estadísticas (`StatsMoneyTodayMemory`). Lo pone
    /// `DetailContainerView`; fuera de él, `nil` y cada hero calcula el suyo.
    @Entry var statsMoneyTodayMemory: StatsMoneyTodayMemory? = nil
    /// Lo calculado es de otro período: el elegido aún se está calculando. Lo pone `DetailContainerView`
    /// (`StatsHeroPendingLogic`); fuera de él, `false`. Lo lee lo que se tapa mientras tanto (la franja de salud).
    @Entry var statsHeroFiguresPending: Bool = false
    /// Lo mismo para la cifra grande y sus dos lados, que no se tapan: esperan a la vista y ruedan (`RelevoDePeriodo`).
    @Entry var statsHeroCifras: RelevoDePeriodo.Cifras = .alDia
}

/// El período de unas cifras de Estadísticas: el elegido y, con «Personalizado», su rango.
struct StatsHeroPeriodKey: Equatable {
    let period: DetailPeriod
    let customRange: DateInterval?

    init(period: DetailPeriod, customRange: DateInterval?) {
        self.period = period
        // El rango solo cuenta con «Personalizado»: en los demás períodos la sesión puede guardar el último elegido.
        self.customRange = period == .custom ? customRange : nil
    }
}

/// Barrido de la build 8 (24-nov-2026): con datos pesados, cambiar de período en Estadísticas dejaba unos segundos el
/// ingreso y el gasto del período anterior bajo el rótulo nuevo. Mientras la última pasada completa sea de otro período,
/// sus cifras están pendientes: qué hace el hero con ellas lo dice `RelevoDePeriodo`. Antes de la primera pasada no hace falta: tapa la página `StatisticsLoadingSkeleton`.
enum StatsHeroPendingLogic {
    static func isPending(hasCalculatedOnce: Bool, calculated: StatsHeroPeriodKey?, current: StatsHeroPeriodKey) -> Bool {
        guard hasCalculatedOnce else { return false }
        return calculated != current
    }
}

/// La cifra grande de un hero crece con el texto de accesibilidad, con techo, como la del Panel (`HeroMonthView`, card
/// eb9i). Con los 36 pt fijos de `panelHeroAmount`, a AX5 las líneas de debajo medían más que la cifra en Estadísticas,
/// Registros y Pagos planificados (barrido de la build 8). Hasta xxxLarge sigue siendo el token de siempre.
struct HeroFigureFonts: DynamicProperty {
    @ScaledMetric(relativeTo: .largeTitle) private var scaledSize: CGFloat = 36
    /// Símbolo y decimales, en la misma proporción que el token (17 de 36).
    @ScaledMetric(relativeTo: .largeTitle) private var scaledSecondarySize: CGFloat = 17
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// El techo del Panel: el `largeTitle` de AX5. Con el `minimumScaleFactor(0.7)` de `AmountText` no baja de 42 pt.
    static let maxSize: CGFloat = 60
    /// Lo que acompaña a la cifra (rótulo, líneas de debajo) deja de crecer en AX2, como en el Panel: no compite con ella.
    static let sidesMaxTypeSize = DynamicTypeSize.accessibility2

    var figure: Font {
        guard dynamicTypeSize.isAccessibilitySize else { return DS.Typography.panelHeroAmount }
        // A11Y-DT: tamaño escalado a mano con techo; el token es fijo a propósito y aquí tiene que crecer.
        return .system(size: min(scaledSize, Self.maxSize), weight: .semibold)
    }

    var secondary: Font {
        guard dynamicTypeSize.isAccessibilitySize else { return DS.Typography.panelHeroAmountSecondary }
        // A11Y-DT: el mismo techo, en la proporción del token.
        return .system(size: min(scaledSecondarySize, Self.maxSize * 17 / 36), weight: .regular)
    }
}

/// De dónde sale «Tu dinero hoy»: los movimientos y las cuentas que ya cargó la pantalla.
struct StatsHeroMoneySource {
    let accounts: [Account]
    let transactions: [TransactionItem]
    /// `DetailContainerViewModel.dataGeneration`: avanza con cada recarga que trae algo.
    let dataGeneration: Int
}

struct StatsHeroView<Period: View>: View {
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(SessionState.self) private var sessionState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// La memoria de «Tu dinero hoy» del contenedor de Estadísticas; `nil` fuera de él (la pestaña Registros).
    @Environment(\.statsMoneyTodayMemory) private var moneyMemory
    /// Si las cifras que hay son de otro período y cómo esperan a las del elegido.
    @Environment(\.statsHeroCifras) private var cifrasDelPeriodo
    private var figureFonts = HeroFigureFonts()

    let caption: StatsHeroCaption
    /// La cifra cuando es de un lado (gasto, ingreso o total); `nil` si no hay nada que enseñar. Con `.moneyToday` no se lee.
    var sideFigure: StatsMoneyTodayLogic.Figure?
    /// Ingresos y gastos; `nil` mientras no hay resumen del período.
    var flow: StatsHeroFlow?
    /// «Solo gastos»: la variación del gasto bajo la cifra (`.some(nil)` = sin período anterior). Fuera de ese modo, `nil`.
    var expensesOnlyVariation: Double?? = nil
    let money: StatsHeroMoneySource
    let currencyCode: String
    var natureFilter: StatsHeroNatureFilter?
    var isShort = false
    let verticalPadding: CGFloat
    var figureIdentifier = "stats_hero_amount"
    var incomeIdentifier = "stats_kpi_income"
    var expenseIdentifier = "stats_kpi_expense"
    @ViewBuilder var period: Period

    /// La hoja del «?»: qué es la cifra y cómo se calcula.
    @State private var heroInfo: HeroInfoRequest?
    /// «Tu dinero hoy» ya calculado; `nil` hasta el primer cálculo, para no pintar un 0 que luego rueda.
    @State private var moneyFigure: StatsMoneyTodayLogic.Figure?
    /// La última petición de recalcular «Tu dinero hoy» tras un cambio: las anteriores, aún en espera, no calculan.
    @State private var moneyRequest = 0
    /// «Tu dinero hoy» calculado por tramos, a la espera de enseñarse.
    @State private var dinero = DineroPorTramos()

    var body: some View {
        let figure = displayedFigure
        let isClosed = self.isClosed
        let enEspera = cifrasDelPeriodo == .enEspera
        // «Solo gastos» sin gastos (lote C, 2026-12): el rótulo se queda y en el sitio de la cifra va «Sin gastos aún» o
        // «Sin gastos en este período». Fuera del modo, `nil` y el hero sigue como siempre (sin rótulo ni cifra).
        let emptyText = SoloGastosEstadisticasLogic.heroEmptyText(
            isExpensesOnlyMode: sessionState.isExpensesOnlyMode,
            caption: caption,
            hasFigure: figure != nil,
            isClosed: isClosed
        )
        SummaryHeaderStack(isShort: isShort, verticalPadding: verticalPadding) {
            period
        } caption: {
            if figure != nil || emptyText != nil {
                HStack(spacing: DS.Spacing.xs) {
                    captionLabel(isClosed: isClosed)
                    HeroInfoButton(identifier: "stats_hero_info") {
                        heroInfo = HeroInfoRequest(
                            topic: HeroClaroLogic.topic(for: caption),
                            figureLabel: captionText(isClosed: isClosed),
                            isClosedPeriod: isClosed,
                            cifra: cifra,
                            period: sessionState.selectedPeriod
                        )
                    }
                }
                .dynamicTypeSize(...HeroFigureFonts.sidesMaxTypeSize)
            }
        } figure: {
            if let figure {
                AmountText(
                    value: figure.value,
                    currencyCode: currencyCode,
                    font: figureFonts.figure, secondaryFont: figureFonts.secondary,
                    isEstimate: figure.isApproximate,
                    animatesValue: true
                )
                .accessibilityIdentifier(figureIdentifier)
                .cifraEnEspera(enEspera)
            } else if let emptyText {
                Text(emptyText.text)
                    .font(DS.Typography.title3)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .dynamicTypeSize(...HeroFigureFonts.sidesMaxTypeSize)
                    .accessibilityIdentifier("stats_hero_empty")
                    // No hay cifra que conservar: «Sin gastos» del período de antes se tapa.
                    .yalaSkeleton(cifrasDelPeriodo != .alDia)
            }
        } detail: {
            if figure != nil {
                if sessionState.isExpensesOnlyMode {
                    // La fila de flechas sería solo el gasto, que ya es la cifra grande: queda su variación.
                    if let variation = expensesOnlyVariation {
                        ExpensesOnlyHeroVariation(variation: variation)
                            .dynamicTypeSize(...HeroFigureFonts.sidesMaxTypeSize)
                            .cifraEnEspera(enEspera)
                    }
                } else if let flow {
                    flowRow(flow)
                        .cifraEnEspera(enEspera)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isHeader)
        .heroInfoSheet($heroInfo, currencyCode: currencyCode)
        .onChange(of: moneyInputs, initial: true) { old, inputs in
            // Al montarse, en el acto: una página que vuelve encuentra la cifra en la memoria y no parpadea. Cuando cambian
            // los datos o los filtros, una vuelta después (tirones 2.3.1).
            if old == inputs { recalculateMoney(inputs) } else { recalculateMoneyAfterThisUpdate() }
        }
        // La cifra que esperaba al período nuevo llega a la vez que las demás, con el cálculo pesado ya hecho: antes, la
        // rueda se quedaba parada a medio giro mientras duraba.
        .onChange(of: enEspera) { _, sigue in
            if !sigue { recalculateMoney(moneyInputs) }
        }
        // Elegir otra cifra es un toque sobre ella: se calcula en el acto, para que el nombre nuevo no salga un instante con
        // el importe de la anterior. Va después del de arriba, y así deja sin efecto su recálculo aplazado.
        .onChange(of: cifra) {
            moneyRequest &+= 1
            recalculateMoney(moneyInputs)
        }
    }

    // MARK: - La cifra

    private var isClosed: Bool {
        PeriodTenseLogic.isClosed(period: sessionState.selectedPeriod, customRange: sessionState.customDateRange)
    }

    private var displayedFigure: StatsMoneyTodayLogic.Figure? {
        guard caption == .moneyToday else { return sideFigure }
        guard !money.accounts.isEmpty else { return nil }
        guard cifra == .queda else { return moneyFigure }
        guard let queda else { return nil }
        let pintada = CifraGrandeLogic.pintada(.queda, queda)
        return .init(value: pintada.value, isApproximate: pintada.isEstimate)
    }

    /// La cifra que eligió la persona para toda la app (YAL-24). Solo cuenta con el rótulo de las cuentas: los estados de
    /// un lado (métrica, chip, «Solo gastos») siguen enseñando su lado.
    private var cifra: CifraGrande { CifraGrandeStore.shared.elegida }

    /// «Te queda», con su signo: los ingresos menos los gastos que se ven debajo.
    private var queda: CifraGrandeFigura? {
        flow.map { CifraGrandeLogic.queda(income: $0.income, expense: $0.expense, isEstimate: $0.netIsApproximate) }
    }

    private func captionText(isClosed: Bool) -> String {
        guard caption == .moneyToday else { return caption.text(isClosed: isClosed) }
        return CifraGrandeLogic.rotulo(
            cifra, valor: queda?.value ?? 0, period: sessionState.selectedPeriod, isClosed: isClosed)
    }

    /// El rótulo. El de las cuentas es, como en el Panel, el botón que cambia la cifra grande.
    @ViewBuilder
    private func captionLabel(isClosed: Bool) -> some View {
        if caption == .moneyToday {
            CifraGrandeRotulo(
                text: captionText(isClosed: isClosed),
                period: sessionState.selectedPeriod,
                isClosed: isClosed,
                textIdentifier: "stats_hero_caption",
                menuIdentifier: "stats_hero_figure_menu"
            )
        } else {
            HeroHeaderLabel(text: captionText(isClosed: isClosed))
                .accessibilityIdentifier("stats_hero_caption")
        }
    }

    /// Lo que mueve «Tu dinero hoy» (`StatsHeroMoneyInputs`).
    private var moneyInputs: StatsHeroMoneyInputs {
        let closed = isClosed
        let interval = closed
            ? sessionState.selectedPeriod.dateInterval(customRange: sessionState.customDateRange)
            : nil
        return StatsHeroMoneyInputs(
            needed: caption == .moneyToday,
            generation: money.dataGeneration,
            transactionCount: money.transactions.count,
            accountScopes: money.accounts.map {
                "\($0.shortcutID.uuidString)|\($0.type)|\($0.parentAccountID?.uuidString ?? "")|\($0.sumsInBalance)"
            },
            currencyCode: currencyCode,
            includeGroups: appPreferences.includeGroupsInPanelTotal,
            overrides: CifraGrandeLogic.cuentasQueSuman(
                cifra, preferencia: appPreferences.panelMoneyAccountOverrides, cuentas: money.accounts.map(\.shortcutID)),
            selectedAccountIDs: sessionState.selectedAccountIDs,
            excludedAccountIDs: sessionState.excludedAccountIDs,
            closedAt: interval.map { StatsMoneyTodayLogic.asOf(isClosed: true, interval: $0) }
        )
    }

    private func recalculateMoney(_ inputs: StatsHeroMoneyInputs) {
        guard inputs.needed else { return }
        // Ya se está calculando por tramos con lo mismo: esa tarea la enseña al terminar.
        if dinero.enCurso == inputs {
            dinero.seEspera = true
            return
        }
        // Dentro de Estadísticas, la cifra ya calculada por otra página del mismo contenedor con las mismas entradas se
        // reutiliza: cada página que se montaba al cambiar de chip la volvía a calcular (`StatsMoneyTodayMemory`).
        guard let memory = moneyMemory else {
            let figure = computeMoney(inputs)
            if figure != moneyFigure { moneyFigure = figure }
            return
        }
        let figure = memory.figure(for: inputs, day: Calendar.current.startOfDay(for: .now)) { computeMoney(inputs) }
        if figure != moneyFigure { moneyFigure = figure }
    }

    /// «Tu dinero hoy» recorre todo el historial (73-146 ms con 3.100 registros en el iPhone 14). Calculado dentro del
    /// cambio que lo pide, se sumaba al repintado de la lista en el mismo bloqueo: al entrar en Registros llegaban juntos
    /// los datos, la lista y esta cifra. Va una vuelta del hilo después, con la cifra anterior a la vista mientras, y con
    /// las entradas de ESE momento: si llegan otras antes, la última manda y la anterior no calcula.
    private func recalculateMoneyAfterThisUpdate() {
        moneyRequest &+= 1
        let request = moneyRequest
        Task { @MainActor in
            do {
                try await Task.sleep(for: .milliseconds(1))
            } catch {
                return
            }
            // La última, y si espera a su período no calcula: lo hace al llegar sus cifras (`onChange(of: enEspera)`).
            guard request == moneyRequest else { return }
            // Recorre el historial cediendo el hilo, también mientras espera a su período: al llegar ya está hecha.
            let inputs = moneyInputs
            if inputs.needed { await calcularDineroPorTramos(inputs, request: request) }
            guard request == moneyRequest else { return }
            // Su período llegó mientras calculaba: se enseña ya.
            if dinero.seEspera {
                recalculateMoney(inputs)
                return
            }
            if cifrasDelPeriodo == .enEspera { return }
            recalculateMoney(moneyInputs)
        }
    }

    private func calcularDineroPorTramos(_ inputs: StatsHeroMoneyInputs, request: Int) async {
        dinero.enCurso = inputs
        dinero.seEspera = false
        defer { if dinero.enCurso == inputs { dinero.enCurso = nil } }
        do {
            let figure = try await DineroPorTramos.figura(
                money, inputs: inputs, cesion: CesionDelHilo(sigue: { request == moneyRequest }))
            dinero.lista = (inputs, Calendar.current.startOfDay(for: .now), figure)
        } catch {
            // Llegó otra petición: la cifra la calcula ella.
            return
        }
    }

    private func computeMoney(_ inputs: StatsHeroMoneyInputs) -> StatsMoneyTodayLogic.Figure {
        if let lista = dinero.lista, lista.inputs == inputs, lista.dia == Calendar.current.startOfDay(for: .now) {
            return lista.figura
        }
        return dineroDeUnaVez(inputs)
    }

    private func dineroDeUnaVez(_ inputs: StatsHeroMoneyInputs) -> StatsMoneyTodayLogic.Figure {
        StatsMoneyTodayLogic.figure(
            accounts: money.accounts,
            transactions: money.transactions,
            currencyCode: inputs.currencyCode,
            includeGroups: inputs.includeGroups,
            selectedAccountIDs: inputs.selectedAccountIDs,
            excludedAccountIDs: inputs.excludedAccountIDs,
            overrides: inputs.overrides,
            asOf: inputs.closedAt ?? .now
        )
    }

    // MARK: - Ingresos y gastos

    @ViewBuilder
    private func flowRow(_ flow: StatsHeroFlow) -> some View {
        // Con texto de accesibilidad van en dos líneas (`AdaptiveRowStack`), y cada chip de variación baja bajo su cifra
        // (`AmountWithChipStack`): en una sola, la cifra de gastos se quedaba en «……».
        AdaptiveRowStack(spacing: DS.Spacing.lg, stackedSpacing: DS.Spacing.xs) {
            flowSide(.income, flow: flow)
            flowSide(.expense, flow: flow)
        }
        // Detalle de la cifra, como en el Panel: deja de crecer en AX2 para que la cifra siga siendo lo mayor del hero.
        .dynamicTypeSize(...HeroFigureFonts.sidesMaxTypeSize)
        // El lado que no filtra se atenúa animado. Implícita: en una pestaña un `withAnimation` no anima.
        .dsAnimation(DS.Animation.selection, value: natureFilter?.selected, reduceMotion: reduceMotion)
    }

    @ViewBuilder
    private func flowSide(_ nature: TransactionNature, flow: StatsHeroFlow) -> some View {
        let isIncome = nature == .income
        let value = isIncome ? flow.income : flow.expense
        let isEstimate = isIncome ? flow.incomeIsApproximate : flow.expenseIsApproximate
        let label = isIncome ? L10n.Accessibility.metricIncome : L10n.Accessibility.metricExpense
        let spoken = appPreferences.currencyHablada(value, currencyCode: currencyCode, isEstimate: isEstimate)
        let side = AmountWithChipStack {
            Image(systemName: isIncome ? "arrow.up.right" : "arrow.down.right")
                .font(DS.Typography.labelSmall)
                .foregroundStyle(isIncome ? Color.incomeGraph : Color.expenseGraph)
                .accessibilityHidden(true)
            AmountText(
                value: value,
                currencyCode: currencyCode,
                font: DS.Typography.subheadline, secondaryFont: DS.Typography.captionSmall,
                tint: .secondary,
                isEstimate: isEstimate,
                animatesValue: true
            )
            // Sin el rótulo escrito, VoiceOver tiene que decir de qué lado es la cifra: «Ingreso, S/ 500». El importe se
            // queda en la etiqueta, donde lo leía antes (y lo leen los XCUITest, `IncomeExpenseClassificationUITests`).
            .accessibilityLabel("\(label), \(spoken)")
            .accessibilityIdentifier(isIncome ? incomeIdentifier : expenseIdentifier)
        } chip: {
            if appPreferences.showVariations,
               let variation = isIncome ? flow.incomeVariation : flow.expenseVariation {
                VariationChip(variation: variation, size: .small, isExpenseContext: !isIncome)
            }
        }

        if let natureFilter {
            let dimmed = natureFilter.selected.count == 1 && !natureFilter.selected.contains(nature)
            Button {
                natureFilter.toggle(nature)
            } label: {
                side
                    .contentShape(Rectangle())
                    .opacity(dimmed ? 0.3 : 1.0)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(label)
            // El `accessibilityLabel` del botón tapa el de dentro: sin el valor, VoiceOver no lee la cifra.
            .accessibilityValue(spoken)
        } else {
            side
        }
    }
}

// MARK: - «Tu dinero hoy» por tramos

/// La misma cifra que `StatsMoneyTodayLogic.figure`, con las mismas piezas, en un solo recorrido que cede el hilo (YAL-912).
@MainActor
final class DineroPorTramos {
    var enCurso: StatsHeroMoneyInputs?
    /// Alguien pidió enseñarla mientras se calculaba.
    var seEspera = false
    var lista: (inputs: StatsHeroMoneyInputs, dia: Date, figura: StatsMoneyTodayLogic.Figure)?

    static func figura(
        _ money: StatsHeroMoneySource,
        inputs: StatsHeroMoneyInputs,
        converter: CurrencyConverting = CurrencyConverter.shared,
        cesion: CesionDelHilo
    ) async throws -> StatsMoneyTodayLogic.Figure {
        let asOf = inputs.closedAt ?? .now
        let totalAccounts = PanelTotalAccountsLogic.accountsForTotal(
            money.accounts,
            includeGroups: inputs.includeGroups,
            hasSelectedAccount: PanelTotalAccountsLogic.hasAccountFilter(selectedAccountIDs: inputs.selectedAccountIDs)
        )
        // Del total solo hace falta qué cuentas entran, y eso no recorre los movimientos.
        let total = LiveBalanceCalculator.SumaSaldoVivo(
            accounts: totalAccounts,
            selectedAccountIDs: inputs.selectedAccountIDs,
            excludedAccountIDs: inputs.excludedAccountIDs,
            asOf: asOf
        )
        var suma = LiveBalanceCalculator.SumaSaldoVivo(
            accounts: PanelMoneyScopeLogic.moneyAccounts(
                money.accounts,
                totalAccountIDs: total.eligibleAccountIDs,
                overrides: PanelMoneyScopeLogic.decode(inputs.overrides)),
            asOf: asOf
        )
        var desdeElReloj = 0
        for tx in money.transactions where tx.sigueEnElAlmacen {
            suma.sumar(tx)
            desdeElReloj += 1
            if desdeElReloj >= CesionDelHilo.cadaCuantos {
                desdeElReloj = 0
                try await cesion.cederSiToca()
            }
        }
        cesion.cerrar()
        let desglose = suma.desglose(preferredCurrencyCode: inputs.currencyCode, converter: converter)
        return StatsMoneyTodayLogic.Figure(
            value: (desglose.convertedTotal as NSDecimalNumber).doubleValue,
            isApproximate: desglose.amountsAreApproximate
        )
    }
}
