//
//  PanelWidgetSection.swift
//  Yala
//
//  Widget wrapper views that isolate @Observable tracking from PanelView's body.
//  Each section reads only its own slice of PanelViewModel in its own body scope.
//  Parent-to-child navigation uses viewModel methods, not closure parameters.
//

import SwiftData
import SwiftUI

// MARK: - Tocar un segmento (propuesta A, 2026-10-25)

/// Tocar un segmento de una tarta o un top del Panel pregunta «Ver solo / Ocultar», igual que en Distribución. Sin
/// host del diálogo (una vista previa), ve solo, como antes el toque.
@MainActor
private func askPanelSegment(
    _ ask: ((SegmentFilterChoice) -> Void)?,
    viewModel: PanelViewModel,
    target: SegmentFilterTarget,
    name: String,
    amount: Double?,
    currencyCode: String,
    appPreferences: AppPreferences,
    reduceMotion: Bool
) {
    let choice = viewModel.segmentChoice(
        for: target,
        name: name,
        // Con «Ocultar montos» la pregunta tampoco dice la cifra: es una hoja del Panel, y la hoja no lo cambia.
        amountText: amount.map {
            AmountPrivacy.text(appPreferences.currency($0, currencyCode: currencyCode), hidden: appPreferences.panelAmountsHidden)
        }
    )
    if let ask {
        ask(choice)
    } else {
        DS.Haptic.selection()
        // En seco: es un filtro y reemplaza la página (card oxyr).
        choice.showOnly()
    }
}

// MARK: - Widget Router

/// Routes a WidgetConfig to the appropriate section wrapper.
/// Reads only `config.type` — all ViewModel reads happen in child bodies.
struct PanelWidgetRouter: View {
    let config: WidgetConfig
    let viewModel: PanelViewModel
    let sessionState: SessionState
    let currencyCode: String
    let showVariations: Bool
    let reduceMotion: Bool
    @Binding var showBudgetFavoritesSettings: Bool

    var body: some View {
        widget.modifier(WidgetsAntesDelPrimerCalculo(viewModel: viewModel, type: config.type, small: config.size == .small))
    }

    @ViewBuilder
    private var widget: some View {
        switch config.type {
        case .trend:
            PanelTrendSection(viewModel: viewModel, sessionState: sessionState, currencyCode: currencyCode, size: config.size)
        case .topSpending:
            PanelCategoriesSection(viewModel: viewModel, currencyCode: currencyCode, size: config.size, showVariations: showVariations, reduceMotion: reduceMotion)
        case .topSubcategories:
            PanelSubcategoriesSection(viewModel: viewModel, currencyCode: currencyCode, size: config.size, showVariations: showVariations, reduceMotion: reduceMotion)
        case .categoriesPie:
            PanelCategoriesPieSection(viewModel: viewModel, currencyCode: currencyCode, size: config.size, showVariations: showVariations, reduceMotion: reduceMotion)
        case .subcategoriesPie:
            PanelSubcategoriesPieSection(viewModel: viewModel, currencyCode: currencyCode, size: config.size, showVariations: showVariations, reduceMotion: reduceMotion)
        case .cashFlow:
            PanelCashFlowSection(viewModel: viewModel, sessionState: sessionState, size: config.size)
        case .latestRecords:
            PanelRecentRecordsSection(viewModel: viewModel, currencyCode: currencyCode)
        case .expensesByNeed:
            PanelNeedTrendSection(viewModel: viewModel, currencyCode: currencyCode, size: config.size, showVariations: showVariations, reduceMotion: reduceMotion)
        case .exchangeRate:
            PanelExchangeRateSection(viewModel: viewModel, currencyCode: currencyCode)
        case .budgets:
            PanelBudgetsSection(viewModel: viewModel, sessionState: sessionState, currencyCode: currencyCode, size: config.size, showBudgetFavoritesSettings: $showBudgetFavoritesSettings)
        case .scheduledPayments:
            PanelScheduledPaymentsSection(viewModel: viewModel, sessionState: sessionState, currencyCode: currencyCode, size: config.size)
        case .weekdayBar:
            PanelWeekdayBarSection(viewModel: viewModel, currencyCode: currencyCode, size: config.size)
        case .tagsPie:
            PanelTagsPieSection(
                viewModel: viewModel,
                sessionState: sessionState,
                currencyCode: currencyCode,
                size: config.size,
                showVariations: showVariations,
                reduceMotion: reduceMotion
            )
        case .gastoDelMes:
            // Cuentas 2.4 · 3: dónde gastas y con qué cuenta, en una tarjeta.
            TuGastoDelMesWidget(viewModel: viewModel, sessionState: sessionState, currencyCode: currencyCode)
        }
    }
}

// MARK: - Antes del primer cálculo

/// El Panel quita su esqueleto al terminar la carga (`isReady`) y calcula después, por etapas: entre medias los widgets no
/// tienen cifras y pintaban su vacío, «Aquí aparecerán tus datos», a quien sí tiene datos (YAL-779). «Cargando» no es «sin
/// datos»: hasta que sale el primer cálculo, el bloque gris del esqueleto con el sitio de cada tarjeta. El widget sigue
/// montado debajo, sin verse, leerse ni tocarse. Lee el ViewModel en su propio `body`, no en el del router.
private struct WidgetsAntesDelPrimerCalculo: ViewModifier {
    let viewModel: PanelViewModel
    let type: WidgetType
    let small: Bool

    /// Cada widget espera a la etapa que publica lo suyo.
    private var calculando: Bool {
        switch type {
        case .budgets, .scheduledPayments: !viewModel.hasCalculatedPlanning
        // `hasCalculatedBalance` sube en la misma vuelta en que se publican la tendencia, el flujo y las categorías.
        default: !viewModel.hasCalculatedBalance
        }
    }

    func body(content: Content) -> some View {
        let calculando = calculando
        content
            .opacity(calculando ? 0 : 1)
            .allowsHitTesting(!calculando)
            .accessibilityHidden(calculando)
            .overlay {
                if calculando {
                    RoundedRectangle(
                        cornerRadius: small ? DS.Panel.smallWidgetRadius : DS.Panel.widgetRadius, style: .continuous
                    )
                    .fill(.thSecondaryText.opacity(0.1))
                    .shimmer()
                    .accessibilityHidden(true)
                }
            }
    }
}

// MARK: - Trend

private struct PanelTrendSection: View {
    @Environment(SceneNavigation.self) private var navigation
    let viewModel: PanelViewModel
    let sessionState: SessionState
    let currencyCode: String
    let size: WidgetSize

    var body: some View {
        TrendsCarouselWidget(
            viewModel: viewModel,
            sessionState: sessionState,
            currencyCode: currencyCode,
            currentBalance: viewModel.currentBalance,
            size: size,
            onShowMore: { viewModel.navigateToStatistics(.trends, in: navigation) },
            headerInfoButton: trendInfoButton
        )
    }

    /// Botón info pedagógico inyectado en el header del Trend. El preview
    /// reusa el VM real (con sus datos actuales) — la gráfica de Trend está
    /// fuertemente acoplada a múltiples propiedades del VM (processedTrendPoints,
    /// rawTrendPoints, processedYDomain, trendType) que no se cargan en un VM
    /// sample minimal sin re-correr el pipeline completo de cálculo.
    private var trendInfoButton: AnyView? {
        AnyView(
            WidgetInfoButton(kind: .trend, viewModel: viewModel) { previewSize in
                TrendsCarouselWidget(
                    viewModel: viewModel,
                    sessionState: sessionState,
                    currencyCode: currencyCode,
                    currentBalance: viewModel.currentBalance,
                    size: previewSize,
                    onShowMore: nil
                )
            }
        )
    }
}

// MARK: - Top Categories

private struct PanelCategoriesSection: View {
    @Environment(\.askSegmentFilter) private var askSegmentFilter
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(SceneNavigation.self) private var navigation
    let viewModel: PanelViewModel
    let currencyCode: String
    let size: WidgetSize
    let showVariations: Bool
    let reduceMotion: Bool

    var body: some View {
        TopCategoriesWidget(
            categories: viewModel.topSpendingCategories,
            currencyCode: currencyCode,
            selectedCategoryID: viewModel.selectedCategoryID,
            onSelectCategory: { id in
                let summary = viewModel.topSpendingCategories.first { $0.id == id }
                askPanelSegment(
                    askSegmentFilter, viewModel: viewModel, target: .category(id),
                    name: summary?.name ?? "", amount: summary?.amount,
                    currencyCode: currencyCode, appPreferences: appPreferences, reduceMotion: reduceMotion
                )
            },
            onShowMore: { viewModel.navigateToStatistics(.categories, in: navigation) },
            size: mapWidgetSize(size),
            headerInfoButton: topCategoriesInfoButton,
            period: viewModel.selectedPeriod,
            previousTotalAmount: viewModel.previousCategoriesTotalAmount,
            showVariationHeader: showVariations && viewModel.selectedPeriod != .allTime,
            variationDisplay: .panelCompact,
            totalIsApproximate: viewModel.categoriesTotalIsApproximate
        )
    }

    /// Botón info pedagógico inyectado en el header. Reusa las categorías reales
    /// del VM (@Model) — empty state visual si el user no tiene categorías.
    private var topCategoriesInfoButton: AnyView? {
        AnyView(
            WidgetInfoButton(kind: .topCategories, viewModel: viewModel) { previewSize in
                TopCategoriesWidget(
                    categories: viewModel.topSpendingCategories,
                    currencyCode: currencyCode,
                    selectedCategoryID: nil,
                    onSelectCategory: nil,
                    onShowMore: nil,
                    size: mapWidgetSize(previewSize),
                    period: viewModel.selectedPeriod,
                    previousTotalAmount: nil,
                    showVariationHeader: false
                )
            }
        )
    }
}

// MARK: - Top Subcategories

private struct PanelSubcategoriesSection: View {
    @Environment(\.askSegmentFilter) private var askSegmentFilter
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(SceneNavigation.self) private var navigation
    @Bindable var viewModel: PanelViewModel
    let currencyCode: String
    let size: WidgetSize
    let showVariations: Bool
    let reduceMotion: Bool

    var body: some View {
        TopSubcategoriesWidget(
            subcategories: viewModel.topSubcategories,
            currencyCode: currencyCode,
            globalCategoryFilterID: viewModel.selectedCategoryID,
            localCategoryFilterID: $viewModel.subcategoriesWidgetFilter,
            onSelectSubcategory: { subcategoryID in
                let summary = viewModel.topSubcategories.first { $0.persistentID == subcategoryID }
                askPanelSegment(
                    askSegmentFilter, viewModel: viewModel, target: .subcategory(subcategoryID),
                    name: summary?.subcategoryName ?? "", amount: summary?.amount,
                    currencyCode: currencyCode, appPreferences: appPreferences, reduceMotion: reduceMotion
                )
            },
            selectedSubcategoryIDs: viewModel.selectedSubcategoryIDs,
            onShowMore: { viewModel.navigateToStatistics(.categories, in: navigation) },
            size: mapWidgetSize(size),
            headerInfoButton: topSubcategoriesInfoButton,
            period: viewModel.selectedPeriod,
            previousTotalAmount: viewModel.previousSubcategoriesTotalAmount,
            showVariationHeader: showVariations && viewModel.selectedPeriod != .allTime,
            variationDisplay: .panelCompact
        )
    }

    /// Botón info pedagógico inyectado en el header. Reusa el VM real
    /// (subcategorías @Model) — respeta el filtro global y local existentes.
    private var topSubcategoriesInfoButton: AnyView? {
        AnyView(
            WidgetInfoButton(kind: .topSubcategories, viewModel: viewModel) { previewSize in
                TopSubcategoriesWidget(
                    subcategories: viewModel.topSubcategories,
                    currencyCode: currencyCode,
                    globalCategoryFilterID: viewModel.selectedCategoryID,
                    localCategoryFilterID: .constant(viewModel.subcategoriesWidgetFilter),
                    onSelectSubcategory: nil,
                    selectedSubcategoryIDs: [],
                    onShowMore: nil,
                    size: mapWidgetSize(previewSize),
                    period: viewModel.selectedPeriod,
                    previousTotalAmount: nil,
                    showVariationHeader: false
                )
            }
        )
    }
}

// MARK: - Categories Pie

private struct PanelCategoriesPieSection: View {
    @Environment(\.askSegmentFilter) private var askSegmentFilter
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(SceneNavigation.self) private var navigation
    let viewModel: PanelViewModel
    let currencyCode: String
    let size: WidgetSize
    let showVariations: Bool
    let reduceMotion: Bool

    var body: some View {
        CategoriesPieWidget(
            categories: viewModel.topSpendingCategories,
            currencyCode: currencyCode,
            selectedCategoryIDs: viewModel.selectedCategoryID.map { Set([$0]) } ?? [],
            onSelectCategory: { id in
                let summary = viewModel.topSpendingCategories.first { $0.id == id }
                askPanelSegment(
                    askSegmentFilter, viewModel: viewModel, target: .category(id),
                    name: summary?.name ?? "", amount: summary?.amount,
                    currencyCode: currencyCode, appPreferences: appPreferences, reduceMotion: reduceMotion
                )
            },
            onShowDetail: { viewModel.navigateToStatistics(.categories, in: navigation) },
            size: size,
            headerInfoButton: categoriesPieInfoButton,
            period: viewModel.selectedPeriod,
            previousTotalAmount: viewModel.previousCategoriesTotalAmount,
            showVariationHeader: showVariations && viewModel.selectedPeriod != .allTime,
            variationDisplay: .panelCompact,
            totalIsApproximate: viewModel.categoriesTotalIsApproximate
        )
    }

    /// Botón info pedagógico inyectado en el header. El preview reusa el VM real
    /// (categorías @Model) — si está vacío, el widget muestra su empty state.
    private var categoriesPieInfoButton: AnyView? {
        AnyView(
            WidgetInfoButton(kind: .categoriesPie, viewModel: viewModel) { previewSize in
                CategoriesPieWidget(
                    categories: viewModel.topSpendingCategories,
                    currencyCode: currencyCode,
                    selectedCategoryIDs: [],
                    onSelectCategory: nil,
                    onShowDetail: nil,
                    size: previewSize,
                    period: viewModel.selectedPeriod,
                    previousTotalAmount: nil,
                    showVariationHeader: false
                )
            }
        )
    }
}

// MARK: - Subcategories Pie

private struct PanelSubcategoriesPieSection: View {
    @Environment(\.askSegmentFilter) private var askSegmentFilter
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(SceneNavigation.self) private var navigation
    let viewModel: PanelViewModel
    let currencyCode: String
    let size: WidgetSize
    let showVariations: Bool
    let reduceMotion: Bool

    var body: some View {
        SubcategoriesPieWidget(
            subcategories: viewModel.topSubcategories,
            currencyCode: currencyCode,
            selectedCategoryID: viewModel.selectedCategoryID,
            selectedSubcategoryIDs: viewModel.selectedSubcategoryIDs,
            onSelectSubcategory: { subcategoryID in
                let summary = viewModel.topSubcategories.first { $0.persistentID == subcategoryID }
                askPanelSegment(
                    askSegmentFilter, viewModel: viewModel, target: .subcategory(subcategoryID),
                    name: summary?.subcategoryName ?? "", amount: summary?.amount,
                    currencyCode: currencyCode, appPreferences: appPreferences, reduceMotion: reduceMotion
                )
            },
            onShowDetail: { viewModel.navigateToStatistics(.categories, in: navigation) },
            size: size,
            headerInfoButton: subcategoriesPieInfoButton,
            period: viewModel.selectedPeriod,
            previousTotalAmount: viewModel.previousSubcategoriesTotalAmount,
            showVariationHeader: showVariations && viewModel.selectedPeriod != .allTime,
            variationDisplay: .panelCompact,
            totalIsApproximate: viewModel.subcategoriesTotalIsApproximate
        )
    }

    /// Botón info pedagógico inyectado en el header. El preview reusa el VM real
    /// (subcategorías @Model) — respeta el filtro de categoría global existente.
    private var subcategoriesPieInfoButton: AnyView? {
        AnyView(
            WidgetInfoButton(kind: .subcategoriesPie, viewModel: viewModel) { previewSize in
                SubcategoriesPieWidget(
                    subcategories: viewModel.topSubcategories,
                    currencyCode: currencyCode,
                    selectedCategoryID: viewModel.selectedCategoryID,
                    selectedSubcategoryIDs: [],
                    onSelectSubcategory: nil,
                    onShowDetail: nil,
                    size: previewSize,
                    period: viewModel.selectedPeriod,
                    previousTotalAmount: nil,
                    showVariationHeader: false
                )
            }
        )
    }
}

// MARK: - Tags Pie (P20-09)

private struct PanelTagsPieSection: View {
    @Environment(\.askSegmentFilter) private var askSegmentFilter
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(SceneNavigation.self) private var navigation
    let viewModel: PanelViewModel
    let sessionState: SessionState
    let currencyCode: String
    let size: WidgetSize
    let showVariations: Bool
    let reduceMotion: Bool

    var body: some View {
        TagsPieWidget(
            tags: viewModel.topTags,
            currencyCode: currencyCode,
            selectedTagIDs: viewModel.selectedTags,
            onSelectTag: { id in
                let summary = viewModel.topTags.first { $0.id == id }
                askPanelSegment(
                    askSegmentFilter, viewModel: viewModel, target: .tag(id),
                    name: summary?.tag.name ?? "", amount: summary?.amount,
                    currencyCode: currencyCode, appPreferences: appPreferences, reduceMotion: reduceMotion
                )
            },
            onShowDetail: { viewModel.navigateToStatistics(.categories, in: navigation) },
            size: size,
            headerInfoButton: tagsPieInfoButton,
            period: viewModel.selectedPeriod,
            customRange: sessionState.customDateRange,
            previousTotalAmount: viewModel.previousTagsTotalAmount,
            showVariationHeader: showVariations && viewModel.selectedPeriod != .allTime,
            variationDisplay: .panelCompact,
            totalIsApproximate: viewModel.tagsTotalIsApproximate
        )
    }

    /// Botón info pedagógico inyectado en el header. El preview reusa los tags
    /// reales del VM (@Model) — empty state visual si el user no tiene tags.
    private var tagsPieInfoButton: AnyView? {
        AnyView(
            WidgetInfoButton(kind: .tagsPie, viewModel: viewModel) { previewSize in
                TagsPieWidget(
                    tags: viewModel.topTags,
                    currencyCode: currencyCode,
                    selectedTagIDs: [],
                    onSelectTag: nil,
                    onShowDetail: nil,
                    size: previewSize,
                    period: viewModel.selectedPeriod,
                    customRange: sessionState.customDateRange,
                    previousTotalAmount: nil,
                    showVariationHeader: false
                )
            }
        )
    }
}

// MARK: - Cash Flow

private struct PanelCashFlowSection: View {
    @Environment(SceneNavigation.self) private var navigation
    let viewModel: PanelViewModel
    let sessionState: SessionState
    let size: WidgetSize

    var body: some View {
        if let summary = viewModel.cashFlowSummary {
            CashFlowWidget(
                summary: summary,
                size: size,
                period: viewModel.selectedPeriod.rawValue,
                grouping: viewModel.cashFlowGrouping,
                interval: viewModel.currentInterval,
                onShowDetail: { viewModel.navigateToStatistics(.trends, in: navigation) },
                displayMode: viewModel.trendType,
                previousAmount: viewModel.cashFlowPreviousNet,
                previousAmountIsApproximate: viewModel.cashFlowPreviousNetIsApproximate,
                variationDisplay: .panelCompact,
                selectedTransactionNatures: viewModel.selectedTransactionNatures,
                isExpensesOnlyMode: sessionState.isExpensesOnlyMode,
                headerInfoButton: cashFlowInfoButton(realSummary: summary)
            )
        } else {
            YalaEmptyState(
                icon: "chart.bar.fill",
                title: L10n.Empty.noData,
                message: L10n.Statistics.noRecordsDescription
            )
            .frame(height: 200)
        }
    }

    /// Botón info pedagógico inyectado en el header del CashFlow. El preview
    /// reusa el summary real cuando hay datos; sino el `previewSample`.
    private func cashFlowInfoButton(realSummary: CashFlowSummary) -> AnyView {
        AnyView(
            WidgetInfoButton(kind: .cashFlow, viewModel: viewModel) { previewSize in
                CashFlowWidget(
                    summary: realSummary.chartData.isEmpty ? .previewSample : realSummary,
                    size: previewSize,
                    period: viewModel.selectedPeriod.rawValue,
                    grouping: viewModel.cashFlowGrouping,
                    interval: viewModel.currentInterval,
                    onShowDetail: nil,
                    displayMode: viewModel.trendType,
                    previousAmount: nil,
                    selectedTransactionNatures: [],
                    showInfoHint: false,
                    // La vista previa enseña el widget como está en el Panel: con «Solo gastos», sin ingresos ni la barra
                    // de gastos escalada contra ellos (lote B de hallazgos 2.3.1).
                    isExpensesOnlyMode: sessionState.isExpensesOnlyMode
                )
            }
        )
    }
}

// MARK: - Recent Records

private struct PanelRecentRecordsSection: View {
    @Environment(SceneNavigation.self) private var navigation
    @Environment(\.openPanelRecord) private var openPanelRecord
    let viewModel: PanelViewModel
    let currencyCode: String

    var body: some View {
        // Sin cabecera propia: la sección ya se llama «Últimos registros» justo encima (UX 2.2 · L3-12) y su «?» va en
        // esa fila, antes del chevron (`PanelRecentRecordsInfoButton`, card gisw).
        RecentRecordsWidget(
            records: viewModel.latestRecords,
            currencyCode: currencyCode,
            onShowMore: { viewModel.navigateToStatistics(.records, in: navigation) },
            showsTitle: false,
            onOpenRecord: openPanelRecord.map { action in { action($0) } }
        )
    }
}

/// Botón info pedagógico de «Últimos registros», en la fila del título de la sección. Reusa el VM real
/// (TransactionItem @Model) — empty state visual si el VM no tiene datos.
struct PanelRecentRecordsInfoButton: View {
    let viewModel: PanelViewModel
    let currencyCode: String

    var body: some View {
        WidgetInfoButton(kind: .recentRecords, viewModel: viewModel) { _ in
            RecentRecordsWidget(
                records: viewModel.latestRecords,
                currencyCode: currencyCode,
                onShowMore: nil
            )
        }
    }
}

// MARK: - Need Trend

private struct PanelNeedTrendSection: View {
    @Environment(\.askSegmentFilter) private var askSegmentFilter
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(SceneNavigation.self) private var navigation
    let viewModel: PanelViewModel
    let currencyCode: String
    let size: WidgetSize
    let showVariations: Bool
    let reduceMotion: Bool

    private var isIncomeMode: Bool {
        viewModel.selectedTransactionNatures == [.income]
    }

    var body: some View {
        NeedTrendWidget(
            trendPoints: viewModel.needTrendPoints,
            selectedNeeds: viewModel.selectedNeeds,
            currencyCode: currencyCode,
            size: mapWidgetSize(size),
            grouping: viewModel.needGrouping,
            interval: viewModel.currentInterval,
            onSelectNeed: { need in
                let amount = NeedTrendHelper.netAmount(of: need, in: viewModel.needTrendPoints)
                askPanelSegment(
                    askSegmentFilter, viewModel: viewModel, target: .need(need),
                    name: need.displayName, amount: amount,
                    currencyCode: currencyCode, appPreferences: appPreferences, reduceMotion: reduceMotion
                )
            },
            onShowDetail: { viewModel.navigateToStatistics(.categories, in: navigation) },
            period: viewModel.selectedPeriod,
            previousTotalAmount: viewModel.previousNeedTotalAmount,
            previousAmountByNeed: viewModel.previousNeedAmounts,
            showVariationHeader: showVariations && viewModel.selectedPeriod != .allTime,
            variationDisplay: .panelCompact,
            isIncomeMode: isIncomeMode,
            headerInfoButton: needTrendInfoButton
        )
    }

    /// Botón info pedagógico inyectado en el header. Si el VM no tiene puntos
    /// reales, el preview cae a `[NeedTrendPoint].previewSample` (struct simple,
    /// no @Model). Propaga `isIncomeMode` real para no divergir del estado actual.
    private var needTrendInfoButton: AnyView? {
        AnyView(
            WidgetInfoButton(kind: .expensesByNeed, viewModel: viewModel) { previewSize in
                let previewPoints = viewModel.needTrendPoints.isEmpty
                    ? [NeedTrendPoint].previewSample
                    : viewModel.needTrendPoints
                NeedTrendWidget(
                    trendPoints: previewPoints,
                    selectedNeeds: [],
                    currencyCode: currencyCode,
                    size: mapWidgetSize(previewSize),
                    grouping: viewModel.needGrouping,
                    interval: viewModel.currentInterval,
                    onSelectNeed: { _ in },
                    onShowDetail: nil,
                    period: viewModel.selectedPeriod,
                    previousTotalAmount: nil,
                    previousAmountByNeed: [:],
                    showVariationHeader: false,
                    isIncomeMode: isIncomeMode
                )
            }
        )
    }
}

// MARK: - Exchange Rate

private struct PanelExchangeRateSection: View {
    @Bindable var viewModel: PanelViewModel
    let currencyCode: String

    var body: some View {
        ExchangeRateWidget(
            data: viewModel.exchangeRateWidgetData,
            preferredCurrency: currencyCode,
            selectedCurrencies: $viewModel.selectedComparisonCurrencies,
            grouping: viewModel.exchangeRateGrouping,
            headerInfoButton: exchangeRateInfoButton
        )
    }

    /// Botón info pedagógico inyectado en el header. Si el VM no tiene puntos
    /// reales (o no hay monedas secundarias seleccionadas), el preview cae a
    /// `ExchangeRateWidgetData.previewSample` con 2 monedas demo. `selectedCurrencies`
    /// real propagado para reflejar la elección actual del usuario.
    private var exchangeRateInfoButton: AnyView? {
        AnyView(
            WidgetInfoButton(kind: .exchangeRate, viewModel: viewModel) { _ in
                let usesRealData = exchangeRatePreviewUsesRealData
                ExchangeRateWidget(
                    data: usesRealData ? viewModel.exchangeRateWidgetData : .previewSample,
                    preferredCurrency: currencyCode,
                    selectedCurrencies: .constant(usesRealData
                        ? viewModel.selectedComparisonCurrencies
                        : [.usd, .eur]),
                    grouping: viewModel.exchangeRateGrouping
                )
            }
        )
    }

    private var exchangeRatePreviewUsesRealData: Bool {
        guard let realData = viewModel.exchangeRateWidgetData,
              !realData.chartPoints.isEmpty else { return false }
        return viewModel.selectedComparisonCurrencies.contains { $0.rawValue != currencyCode }
    }
}

// MARK: - Budgets

private struct PanelBudgetsSection: View {
    let viewModel: PanelViewModel
    let sessionState: SessionState
    @Environment(SceneNavigation.self) private var navigation
    let currencyCode: String
    let size: WidgetSize
    @Binding var showBudgetFavoritesSettings: Bool
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        let selectedBudget = sessionState.selectedBudgetID.flatMap { selectedID in
            viewModel.topBudgetSummaries.first { $0.budget.persistentModelID == selectedID }?.budget
        }
        let displayCurrency = selectedBudget?.currencyCode ?? currencyCode

        BudgetsWidget(
            budgets: viewModel.topBudgetSummaries,
            currencyCode: displayCurrency,
            hasBudgetsButNoFavorites: viewModel.hasBudgetsButNoFavorites,
            selectedBudgetID: sessionState.selectedBudgetID,
            onSelectBudget: { budget in
                sessionState.applyBudgetFilters(budget, context: modelContext)
            },
            onShowMore: { navigation.navigateToBudgets() },
            onEditFavorites: { showBudgetFavoritesSettings = true },
            size: mapBudgetsWidgetSize(size),
            headerInfoButton: budgetsInfoButton(displayCurrency: displayCurrency),
            spentApproximateMagnitudes: viewModel.budgetSpentApproximateMagnitudes
        )
    }

    /// Botón info pedagógico inyectado en el header. Propaga `hasBudgetsButNoFavorites`
    /// real para no divergir del estado actual del usuario en el preview.
    private func budgetsInfoButton(displayCurrency: String) -> AnyView? {
        AnyView(
            WidgetInfoButton(kind: .budgets, viewModel: viewModel) { previewSize in
                BudgetsWidget(
                    budgets: viewModel.topBudgetSummaries,
                    currencyCode: displayCurrency,
                    hasBudgetsButNoFavorites: viewModel.hasBudgetsButNoFavorites,
                    selectedBudgetID: nil,
                    onSelectBudget: nil,
                    onShowMore: nil,
                    onEditFavorites: nil,
                    size: mapBudgetsWidgetSize(previewSize),
                    spentApproximateMagnitudes: viewModel.budgetSpentApproximateMagnitudes
                )
            }
        )
    }
}

// MARK: - Scheduled Payments

private struct PanelScheduledPaymentsSection: View {
    @Bindable var viewModel: PanelViewModel
    let sessionState: SessionState
    @Environment(SceneNavigation.self) private var navigation
    let currencyCode: String
    let size: WidgetSize

    var body: some View {
        ScheduledPaymentsWidget(
            data: viewModel.scheduledPaymentsWidget,
            currencyCode: currencyCode,
            size: size,
            filter: $viewModel.scheduledPaymentsWidgetFilter,
            onShowMore: { navigation.navigateToScheduledPayments() },
            headerInfoButton: scheduledPaymentsInfoButton
        )
    }

    /// Botón info pedagógico inyectado en el header. Reusa el VM real con
    /// `filter` actual del binding (sin scrubbing) — `.constant` para el preview
    /// porque no debe mutar el filter del Panel.
    private var scheduledPaymentsInfoButton: AnyView? {
        AnyView(
            WidgetInfoButton(kind: .scheduledPayments, viewModel: viewModel) { previewSize in
                ScheduledPaymentsWidget(
                    data: viewModel.scheduledPaymentsWidget,
                    currencyCode: currencyCode,
                    size: previewSize,
                    filter: .constant(viewModel.scheduledPaymentsWidgetFilter),
                    onShowMore: nil
                )
            }
        )
    }
}

// MARK: - Weekday Bar

private struct PanelWeekdayBarSection: View {
    @Environment(SceneNavigation.self) private var navigation
    let viewModel: PanelViewModel
    let currencyCode: String
    let size: WidgetSize

    var body: some View {
        WeekdayBarPanelWidget(
            data: viewModel.weekdayWidget.weekdaySpending,
            currencyCode: currencyCode,
            size: size,
            onShowMore: { viewModel.navigateToStatistics(.insights, in: navigation) },
            headerInfoButton: weekdayBarInfoButton
        )
    }

    /// Botón info pedagógico inyectado en el header. Si el VM no tiene datos,
    /// el preview cae a `[WeekdaySpending].previewSample` (struct simple).
    private var weekdayBarInfoButton: AnyView? {
        AnyView(
            WidgetInfoButton(kind: .weekdayBar, viewModel: viewModel) { previewSize in
                let real = viewModel.weekdayWidget.weekdaySpending
                let previewData = real.contains { $0.average > 0 } ? real : [WeekdaySpending].previewSample
                WeekdayBarPanelWidget(
                    data: previewData,
                    currencyCode: currencyCode,
                    size: previewSize,
                    onShowMore: nil
                )
            }
        )
    }
}

// MARK: - Helpers

private func mapWidgetSize(_ size: WidgetSize) -> TopCategoriesWidget.CardSize {
    switch size {
    case .small: return .small
    case .medium: return .medium
    case .large: return .large
    }
}

private func mapBudgetsWidgetSize(_ size: WidgetSize) -> BudgetsWidget.CardSize {
    // PP2-06b: BudgetsWidget.CardSize now matches WidgetSize 1:1.
    switch size {
    case .small: return .small
    case .medium: return .medium
    case .large: return .large
    }
}
