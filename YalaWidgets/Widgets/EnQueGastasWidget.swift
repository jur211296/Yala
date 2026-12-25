//
//  EnQueGastasWidget.swift
//  YalaWidgets
//
//  «En qué gastas» (card YAL-691): uno en lugar de los cuatro de categorías y subcategorías. El tamaño decide la forma
//  (mediano, lista; grande, círculo) y una opción cambia de categorías a subcategorías. La lista suma «Otros» para que
//  cuadre con el total del período. Los cuatro de antes siguen en el código, ocultos de la galería de inicio.
//

import WidgetKit
import SwiftUI
import AppIntents

// MARK: - Configuration Intent

struct EnQueGastasWidgetIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource { "widget.spending.title" }
    static var description: IntentDescription { "widget.spending.desc" }

    @Parameter(title: "widget.spending.by", default: .categories)
    var breakdown: SpendingBreakdownOption

    @Parameter(title: "widget.period.type", default: .sameAsApp)
    var period: WidgetPeriodOption
}

// MARK: - Timeline Entry

struct EnQueGastasEntry: TimelineEntry {
    let date: Date
    let breakdown: SpendingBreakdownOption
    let items: [WidgetBreakdownItem]
    /// El total del desglose elegido (`breakdownTotal` o `subcategoryBreakdownTotal`), no el gasto con signo: así las
    /// filas más «Otros» suman lo mismo que el centro del aro (card znu5).
    let total: Double
    let currencyCode: String
    let currencyDisplayFormat: String
    let isPlaceholder: Bool
    let period: WidgetPeriodOption
    /// Marca «≈» del TOTAL. La de cada fila va en su `WidgetBreakdownItem`.
    var totalIsApproximate: Bool = false
    /// Lo aproximado del desglose entero, para la marca de «Otros».
    var approximateMagnitude: Double? = nil
    /// Hora de la foto de la app, para el pie «Actualizado ayer» (`WidgetFreshnessNote`).
    var lastUpdated: Date? = nil

    /// Sin filas pero con total, el gasto es todo sin subcategoría: va entero a «Otros», no es un período sin gastos.
    var isEmpty: Bool { items.isEmpty && abs(total) < WidgetInsightsLogic.breakdownNoiseFloor }

    static var placeholder: EnQueGastasEntry {
        EnQueGastasEntry(
            date: Date(),
            breakdown: .categories,
            items: [
                WidgetBreakdownItem(id: "1", name: "Alimentación", iconName: "fork.knife", colorHex: "22C55E", amount: 1040, percentage: 32),
                WidgetBreakdownItem(id: "2", name: "Hogar", iconName: "house.fill", colorHex: "6366F1", amount: 780, percentage: 24),
                WidgetBreakdownItem(id: "3", name: "Transporte", iconName: "car.fill", colorHex: "00C2CB", amount: 520, percentage: 16),
                WidgetBreakdownItem(id: "4", name: "Entretenimiento", iconName: "gamecontroller.fill", colorHex: "F59E0B", amount: 390, percentage: 12),
                WidgetBreakdownItem(id: "5", name: "Salud", iconName: "heart.fill", colorHex: "FF0080", amount: 325, percentage: 10),
                WidgetBreakdownItem(id: "6", name: "Compras", iconName: "bag.fill", colorHex: "A855F7", amount: 195, percentage: 6)
            ],
            total: 3250,
            currencyCode: "PEN",
            currencyDisplayFormat: "symbol",
            isPlaceholder: true,
            period: .thisMonth
        )
    }
}

// MARK: - Timeline Provider

struct EnQueGastasWidgetProvider: AppIntentTimelineProvider {
    typealias Entry = EnQueGastasEntry
    typealias Intent = EnQueGastasWidgetIntent

    func placeholder(in context: Context) -> EnQueGastasEntry {
        .placeholder
    }

    func snapshot(for configuration: EnQueGastasWidgetIntent, in context: Context) async -> EnQueGastasEntry {
        if context.isPreview {
            return .placeholder
        }
        return createEntry(for: configuration)
    }

    func timeline(for configuration: EnQueGastasWidgetIntent, in context: Context) async -> Timeline<EnQueGastasEntry> {
        let entry = createEntry(for: configuration)
        // La política común (medianoche o +4 h): a medianoche «Este mes» puede pasar a ser otro.
        return Timeline(entries: [entry], policy: .after(WidgetRefresh.nextDate(after: entry.date)))
    }

    private func createEntry(for configuration: EnQueGastasWidgetIntent) -> EnQueGastasEntry {
        let summary = WidgetDataService.calculateSummary(for: configuration.period.toWidgetPeriod)
        let items: [WidgetBreakdownItem]
        let total: Double
        let totalIsApproximate: Bool
        switch configuration.breakdown {
        case .categories:
            items = (summary?.topCategories ?? []).map {
                WidgetBreakdownItem(id: $0.id, name: $0.name, iconName: $0.iconName, colorHex: $0.colorHex,
                                    amount: $0.amount, percentage: $0.percentage, isApproximate: $0.isApproximate ?? false,
                                    approximateMagnitude: $0.approximateMagnitude)
            }
            total = summary?.breakdownTotal ?? 0
            totalIsApproximate = summary?.breakdownIsApproximate ?? false
        case .subcategories:
            items = (summary?.topSubcategories ?? []).map {
                WidgetBreakdownItem(id: $0.id, name: $0.name, iconName: $0.iconName ?? "tag.fill", colorHex: $0.colorHex,
                                    amount: $0.amount, percentage: $0.percentage,
                                    approximateMagnitude: $0.approximateMagnitude)
            }
            total = summary?.subcategoryBreakdownTotal ?? 0
            totalIsApproximate = summary?.subcategoryBreakdownIsApproximate ?? false
        }

        return EnQueGastasEntry(
            date: Date(),
            breakdown: configuration.breakdown,
            items: items,
            total: total,
            currencyCode: WidgetDataService.getPreferredCurrency(),
            currencyDisplayFormat: WidgetDataService.getCurrencyDisplayFormat(),
            isPlaceholder: false,
            period: configuration.period,
            totalIsApproximate: totalIsApproximate,
            approximateMagnitude: summary?.expenseApproximateMagnitude,
            lastUpdated: WidgetDataService.getLastUpdated()
        )
    }
}

// MARK: - Widget View

struct EnQueGastasWidgetView: View {
    @Environment(\.widgetFamily) private var family
    var entry: EnQueGastasEntry

    var body: some View {
        Group {
            if family == .systemLarge {
                circle
            } else {
                list
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetURL(WidgetURLHelper.url(for: entry.breakdown.path))
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: WidgetDS.Spacing.xs) {
            header
            if entry.isEmpty {
                WidgetBreakdownEmpty()
            } else {
                WidgetSpendingList(items: entry.items, total: entry.total, approximateMagnitude: entry.approximateMagnitude,
                                   currencyCode: entry.currencyCode, displayFormat: entry.currencyDisplayFormat)
            }
        }
    }

    private var circle: some View {
        VStack(alignment: .leading, spacing: WidgetDS.Spacing.md) {
            header
            if entry.isEmpty {
                WidgetEmptyRing(maxDiameter: WidgetDS.Chart.donutSizeLargeMax)
            } else {
                WidgetPieBreakdown(
                    items: entry.items,
                    total: entry.total,
                    isEstimate: entry.totalIsApproximate,
                    approximateMagnitude: entry.approximateMagnitude,
                    currencyCode: entry.currencyCode,
                    displayFormat: entry.currencyDisplayFormat
                )
                .layoutPriority(1)
                Spacer(minLength: WidgetDS.Spacing.none)
                WidgetFreshnessNote(lastUpdated: entry.lastUpdated, now: entry.date)
            }
        }
    }

    private var header: some View {
        WidgetBreakdownHeader(
            title: String(localized: "widget.spending.title", bundle: .main),
            shortTitle: entry.breakdown.shortTitle,
            systemImage: "chart.pie.fill",
            period: entry.period.toWidgetPeriod.localizedDisplayName
        )
    }
}

// MARK: - Widget Definition

struct EnQueGastasWidget: Widget {
    let kind: String = "EnQueGastasWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: kind,
            intent: EnQueGastasWidgetIntent.self,
            provider: EnQueGastasWidgetProvider()
        ) { entry in
            EnQueGastasWidgetView(entry: entry)
                .invitesToOpenYalaWithoutData(isPlaceholder: entry.isPlaceholder)
                .invitesToActivateFullWhenGroupsOnly()
                .containerBackground(for: .widget) { WidgetCardBackground() }
        }
        .configurationDisplayName("widget.spending.title")
        .description("widget.spending.desc")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

// MARK: - Previews

#Preview("Medium", as: .systemMedium) {
    EnQueGastasWidget()
} timeline: {
    EnQueGastasEntry.placeholder
}

#Preview("Large", as: .systemLarge) {
    EnQueGastasWidget()
} timeline: {
    EnQueGastasEntry.placeholder
}
