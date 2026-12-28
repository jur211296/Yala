//
//  TopCategoriesWidget.swift
//  Yala
//
//  Created by Yala Refactoring.
//

import SwiftData
import SwiftUI

/// Umbral para descartar invocaciones de `onGeometryChange` con micro-cambios
/// sub-pt — evita layout loop al asignar `@State` en cada pass.
/// Patrón aplicado también en `TopSubcategoriesWidget`. Ver crash 2026-04-30.
private let geometryChangeThreshold: CGFloat = 0.5

struct TopCategoriesWidget: View {
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// «Ocultar montos» del Panel (`AmountPrivacy`).
    @Environment(\.amountsHidden) private var amountsHidden
    let categories: [CategorySpendingSummary]
    let currencyCode: String

    // Filter State
    var selectedCategoryID: PersistentIdentifier?
    var onSelectCategory: ((PersistentIdentifier) -> Void)?

    // Placeholder for future navigation
    var onShowMore: (() -> Void)? = nil

    // MARK: - Layout Variants

    enum CardSize {
        case large
        case medium
        case small
    }

    var size: CardSize = .large
    var limit: Int? = nil  // nil = show all

    /// Slot pedagógico opcional inyectado en el header (Panel Polish #2).
    var headerInfoButton: AnyView? = nil

    // MARK: - Static Formatters (avoid recreation on each render)

    fileprivate static let percentFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .percent
        formatter.maximumFractionDigits = 1
        return formatter
    }()

    // MARK: - Period Comparison

    var period: DetailPeriod = .thisMonth
    var previousTotalAmount: Double? = nil
    var showVariationHeader: Bool = false
    var variationDisplay: VariationDisplayConfig = .full
    /// «≈» del total: es la suma de las mismas categorías que la tarta de categorías, así que lleva su marca
    /// (`PieTotalApproximateMark`; lote B de hallazgos 2.3.1). Las filas siguen sin marca (`fx-category-totals-unmarked`).
    var totalIsApproximate: Bool = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Al cambiar de período, las filas se relevan con el resorte (`RelevoDeFilas`).
    private var movimiento: Bool { Movimiento.activo(reduceMotion: reduceMotion) }

    private var totalAmount: Double {
        categories.reduce(0) { $0 + $1.amount }
    }

    private var variation: Double? {
        guard let previous = previousTotalAmount else { return nil }
        return PreviousPeriodHelper.calculateVariation(
            currentAmount: totalAmount,
            previousAmount: previous
        )
    }

    private var previousInterval: DateInterval {
        PreviousPeriodHelper.previousInterval(for: period, mode: .month, customRange: nil)
    }

    private var comparisonText: String {
        PreviousPeriodHelper.formatComparisonText(
            previousInterval: previousInterval,
            period: period,
            mode: .month
        )
    }

    var body: some View {
        Group {
            if size == .small {
                smallCardContent
            } else {
                VStack(alignment: .leading, spacing: DS.Spacing.md) {
                    headerSection

                    if categories.isEmpty {
                        emptyState
                    } else {
                        contentForSize
                    }
                }
            }
        }
        .frame(
            maxWidth: .infinity,
            maxHeight: .infinity,
            alignment: .topLeading
        )
        .panelCard(small: size == .small)
        .smallCardMinHeight(size == .small)
    }

    // MARK: - Content Switcher

    @ViewBuilder
    private var contentForSize: some View {
        switch size {
        case .large:
            categoriesList(limit: limit ?? 5)
        case .medium:
            categoriesList(limit: limit ?? 3)
        case .small:
            smallCardContent
        }
    }

    // MARK: - Header

    private var headerSection: some View {
        HStack(alignment: .top) {
            // Left: Title and total amount
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.xs) {
                    Text(size == .small ? L10n.Widget.main : L10n.Widget.topCategories)
                        .font(DS.Typography.subheadlineEmphasized)
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    if size != .small {
                        WidgetHeaderInfoSlot(
                            injected: headerInfoButton,
                            legacyTitle: L10n.WidgetType.topSpending,
                            legacyMessage: L10n.Widget.Hint.topCategories
                        )
                    }
                }

                if showVariationHeader && size != .small && !categories.isEmpty {
                    HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.xs) {
                        AmountText(
                            value: totalAmount,
                            currencyCode: currencyCode,
                            font: DS.Typography.headline, secondaryFont: DS.Typography.caption,
                            isEstimate: totalIsApproximate
                        )

                        if variationDisplay.showsPreviousAmountLabel, let prevAmount = previousTotalAmount {
                            Text("vs \(AmountPrivacy.text(appPreferences.number(prevAmount), hidden: amountsHidden))")
                                .font(DS.Typography.caption)
                                .foregroundStyle(.thSecondaryText)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                    }
                }
            }

            Spacer()

            // Right: Variation chip and comparison text (only when showVariationHeader and has data)
            if showVariationHeader && size != .small && !categories.isEmpty && variation != nil {
                VStack(alignment: .trailing, spacing: DS.Spacing.xs) {
                    VariationChip(variation: variation, size: .medium)

                    if variationDisplay.showsComparisonPeriodLabel && !comparisonText.isEmpty {
                        Text(comparisonText)
                            .font(DS.Typography.captionSmall)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                }
            }

        }
    }

    // MARK: - Lists (Large & Medium)

    private func categoriesList(limit: Int) -> some View {
        VStack(spacing: DS.Spacing.lg) {
            let visibleCategories: [CategorySpendingSummary] = categories

            if let maxAmount = visibleCategories.map(\.amount).max() {
                let displayedCategories =
                    limit >= visibleCategories.count ? visibleCategories : Array(visibleCategories.prefix(limit))
                ForEach(RelevoDeFilas.conPuesto(displayedCategories, movimiento: movimiento)) { fila in
                    let summary = fila.fila
                    let isSelected = selectedCategoryID != nil && selectedCategoryID == summary.id
                    let isAnySelected = selectedCategoryID != nil
                    let shouldDim = isAnySelected && !isSelected

                    Button {
                        // «Sin categoría» no tiene categoría que filtrar: no hace nada.
                        if let categoryID = summary.id {
                            onSelectCategory?(categoryID)
                        }
                    } label: {
                        CategoryRow(
                            summary: summary,
                            maxAmount: maxAmount,
                            currencyCode: currencyCode,
                            showNAWhenNil: showVariationHeader
                        )
                    }
                    .buttonStyle(.plain)
                    .opacity(shouldDim ? 0.3 : 1.0)  // Dimming effect
                    .contentShape(Rectangle())  // Make entire row tappable
                    .transition(.relevoDeFila(puesto: fila.puesto, movimiento: movimiento))
                }
            }
        }
    }

    // MARK: - Small Card Content

    private var smallCardContent: some View {
        Group {
            if categories.isEmpty {
                smallEmptyState
            } else {
                let visibleCategories: [CategorySpendingSummary] = categories

                VStack(alignment: .leading, spacing: DS.Spacing.lg) {
                    PanelSmallWidgetHeader(
                        title: L10n.Widget.topCategories,
                        accessibilityLabel: L10n.Panel.seeMoreInDistribution,
                        action: onShowMore,
                        headerInfoButton: headerInfoButton
                    )

                    VStack(alignment: .leading, spacing: DS.Spacing.md) {
                        ForEach(RelevoDeFilas.conPuesto(Array(visibleCategories.prefix(2)), movimiento: movimiento)) { fila in
                            smallCategoryRow(for: fila.fila)
                                .transition(.relevoDeFila(puesto: fila.puesto, movimiento: movimiento))
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    @ViewBuilder
    private func smallCategoryRow(for summary: CategorySpendingSummary) -> some View {
        let color = Color(hex: summary.colorHex)
        let clampedPercentage = max(0, min(100, summary.percentage))
        let isSelected = selectedCategoryID != nil && selectedCategoryID == summary.id
        let shouldDim = selectedCategoryID != nil && !isSelected

        Button {
            // «Sin categoría» no tiene categoría que filtrar: no hace nada.
            if let categoryID = summary.id {
                onSelectCategory?(categoryID)
            }
        } label: {
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                // Línea 1: ícono + nombre (ocupa casi todo el ancho para nombres largos)
                HStack(spacing: DS.Spacing.sm) {
                    ZStack {
                        Circle()
                            .fill(color)
                            .frame(width: 28, height: 28)

                        Image(systemName: summary.iconName ?? "tag.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white)
                            .accessibilityHidden(true)
                    }

                    Text(summary.name)
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)

                    Spacer(minLength: 0)
                }

                // Línea 2: barra de progreso + monto + % (datos compactos juntos)
                HStack(spacing: DS.Spacing.sm) {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(color.opacity(0.15))

                            Capsule()
                                .fill(color)
                                .frame(width: max(0, geo.size.width * CGFloat(clampedPercentage / 100.0)))
                                .barraViva(clampedPercentage)
                        }
                    }
                    .frame(height: 6)

                    Text(formattedAmount(summary.amount, isEstimate: summary.isApproximate))
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        // Con texto de accesibilidad se cortaba («S/ 47…»): cede la barra, no el importe.
                        .minimumScaleFactor(dynamicTypeSize.isAccessibilitySize ? 0.6 : 1)
                        .layoutPriority(dynamicTypeSize.isAccessibilitySize ? 1 : 0)

                    Spacer(minLength: 0)
                }
            }
        }
        .buttonStyle(.plain)
        .opacity(shouldDim ? 0.3 : 1.0)
        .contentShape(Rectangle())
    }

    /// Empty state compacto para el layout `.small` — evita `YalaEmptyState(style: .widget)`
    /// que desborda el alto fijo del card.
    private var smallEmptyState: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            Spacer(minLength: 0)

            Image(systemName: "folder.fill")
                .font(.system(size: 24))
                .foregroundStyle(.secondary)

            Text("—")
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Empty State

    private var emptyState: some View {
        if size == .small {
            YalaEmptyState(icon: "folder.fill", title: L10n.Empty.noExpenses, style: .widget)
        } else {
            YalaEmptyState(
                icon: "folder.fill",
                title: L10n.Widget.noExpensesPeriod,
                message: L10n.Widget.noExpensesDescriptionCategories,
                style: .widget
            )
        }
    }

    // Helpers (moved inside View to be accessible)
    private func formattedAmount(_ value: Double, isEstimate: Bool = false) -> String {
        AmountPrivacy.text(
            appPreferences.currency(value, currencyCode: currencyCode, isEstimate: isEstimate), hidden: amountsHidden
        )
    }

    private func formattedPercentage(_ value: Double) -> String {
        Self.percentFormatter.string(from: NSNumber(value: value / 100.0)) ?? "0%"
    }
}

// MARK: - Category Row Component

private struct CategoryRow: View {
    @Environment(AppPreferences.self) private var appPreferences
    let summary: CategorySpendingSummary
    let maxAmount: Double
    let currencyCode: String
    var showNAWhenNil: Bool = false

    /// Ancho medido de la barra — reemplaza GeometryReader para soportar halfWidthPair.
    @State private var barWidth: CGFloat = 0

    var body: some View {
        HStack(spacing: DS.Spacing.md) {
            // Icon Circle
            ZStack {
                Circle()
                    .fill(Color(hex: summary.colorHex))
                    .frame(width: DS.Icon.badgeLarge, height: DS.Icon.badgeLarge)

                Image(systemName: summary.iconName ?? "tag.fill")  // Use actual category icon
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.white)
                    .accessibilityHidden(true)
            }

            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                // Name and Amount
                HStack {
                    Text(summary.name)
                        .font(DS.Typography.headline)
                        .foregroundStyle(.primary)

                    Spacer()

                    AmountText(
                        value: summary.amount,
                        currencyCode: currencyCode,
                        font: DS.Typography.headline, secondaryFont: DS.Typography.caption,
                        isEstimate: summary.isApproximate
                    )
                }

                // Bar and Percentage
                VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                    // Percentage Text + Variation Chip (inline, chip aligned right)
                    HStack(spacing: DS.Spacing.sm) {
                        Text("\(formattedPercentage(summary.percentage)) \(L10n.Widget.ofExpense)")
                            .font(DS.Typography.captionSmall)
                            .foregroundStyle(.secondary)

                        Spacer()

                        // Variation chip (aligned to right)
                        VariationChip(variation: summary.variation, size: .small, showNAWhenNil: showNAWhenNil)
                    }

                    // Bar
                    // El relleno, en `overlay` del carril: en un `ZStack` el de la primera fila (al 100 %) fijaba el
                    // ancho medido y la barra no encogía al estrechar la ventana (iPhone Duo, iPad).
                    let width = maxAmount > 0 ? max(0, summary.amount / maxAmount) * barWidth : 0
                    Capsule()
                        .fill(DS.Semantic.neutralBackground)
                        .frame(maxWidth: .infinity)
                        .frame(height: 6)
                        .overlay(alignment: .leading) {
                            // Al 22 %: la barra conserva el tono de su categoría —y
                            // con él la lectura de a quién pertenece— sin competir
                            // con el icono, que es quien de verdad identifica. Medido
                            // el 2026-09-02: las barras eran el 47 % de la superficie
                            // de color saturado de la tarjeta, y los iconos el 35 %.
                            Capsule()
                                .fill(Color(hex: summary.colorHex).opacity(0.22))
                                .frame(width: width, height: 6)
                                .barraViva(maxAmount > 0 ? summary.amount / maxAmount : 0)
                        }
                        .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { newWidth in
                            guard abs(newWidth - barWidth) > geometryChangeThreshold else { return }
                            barWidth = newWidth
                        }
                }
            }
        }
    }

    private func formattedPercentage(_ value: Double) -> String {
        TopCategoriesWidget.percentFormatter.string(from: NSNumber(value: value / 100.0)) ?? "0%"
    }
}
