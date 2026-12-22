//
//  QuickEntryWidgets.swift
//  YalaWidgets
//
//  «Registrar» (card YAL-690): el primero de la galería. Pequeño, una vía a elegir; mediano, las tres; grande, las tres y
//  lo último que se registró. «Registrar por voz» y «Foto o archivo» se funden en él: ya no se ofrecen en la galería de la
//  pantalla de inicio, pero NO se borran: quien los tiene puestos se quedaría con el widget congelado.
//

import WidgetKit
import SwiftUI
import AppIntents

// MARK: - Configuration Intent

struct QuickEntryWidgetIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource { "widget.intent.quickEntry.title" }
    static var description: IntentDescription { "widget.intent.quickEntry.desc" }

    @Parameter(title: "widget.quick.opens", default: .manual)
    var action: QuickEntryActionOption

    /// Solo el pequeño elige: el mediano y el grande ya traen las tres vías.
    static var parameterSummary: some ParameterSummary {
        When(widgetFamily: .equalTo, .systemSmall) {
            Summary { \.$action }
        } otherwise: {
            Summary()
        }
    }
}

/// El de los dos retirados, que siempre abren lo mismo: sin opciones que no harían nada.
struct QuickEntryFixedWidgetIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource { "widget.intent.quickEntry.title" }
    static var description: IntentDescription { "widget.intent.quickEntry.desc" }
}

// MARK: - Timeline Entry

struct QuickEntryEntry: TimelineEntry {
    var date: Date
    /// Qué abre el pequeño.
    var action: QuickEntryAction = .manual
    /// Lo último que se registró. Solo lo pinta el grande.
    var transactions: [WidgetTransaction] = []
    var currencyDisplayFormat: String = "symbol"

    static var placeholder: QuickEntryEntry {
        QuickEntryEntry(date: Date())
    }
}

// MARK: - Providers

struct QuickEntryProvider: AppIntentTimelineProvider {
    typealias Entry = QuickEntryEntry
    typealias Intent = QuickEntryWidgetIntent

    /// Las filas del grande debajo de los tres botones.
    static let recordLimit = 3

    func placeholder(in context: Context) -> QuickEntryEntry {
        Self.sample(for: context.family)
    }

    func snapshot(for configuration: QuickEntryWidgetIntent, in context: Context) async -> QuickEntryEntry {
        if context.isPreview {
            return Self.sample(for: context.family)
        }
        return createEntry(for: configuration, family: context.family)
    }

    func timeline(for configuration: QuickEntryWidgetIntent, in context: Context) async -> Timeline<QuickEntryEntry> {
        let entry = createEntry(for: configuration, family: context.family)
        // A medianoche «Hoy» pasa a «Ayer»; los registros nuevos llegan antes, cuando la app guarda.
        return WidgetRefresh.dayAwareTimeline(entry) { midnight in
            var next = entry
            next.date = midnight
            return next
        }
    }

    private func createEntry(for configuration: QuickEntryWidgetIntent, family: WidgetFamily) -> QuickEntryEntry {
        guard family == .systemLarge else {
            return QuickEntryEntry(date: Date(), action: configuration.action.action)
        }
        return QuickEntryEntry(
            date: Date(),
            action: configuration.action.action,
            transactions: WidgetDataService.getRecentTransactions(limit: Self.recordLimit),
            currencyDisplayFormat: WidgetDataService.getCurrencyDisplayFormat()
        )
    }

    /// La muestra de la galería: el grande enseña los registros de ejemplo de «Últimos registros», sin
    /// ingresos en «Solo gastos».
    private static func sample(for family: WidgetFamily) -> QuickEntryEntry {
        var entry = QuickEntryEntry.placeholder
        if family == .systemLarge {
            let samples = LatestRecordsEntry.placeholder.transactions
                .filter { !($0.isIncome && WidgetDataService.isExpensesOnlyMode) }
            entry.transactions = Array(samples.prefix(recordLimit))
        }
        return entry
    }
}

/// El proveedor de los dos retirados: no llevan datos.
struct QuickEntryFixedProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> QuickEntryEntry { .placeholder }

    func snapshot(for configuration: QuickEntryFixedWidgetIntent, in context: Context) async -> QuickEntryEntry {
        .placeholder
    }

    func timeline(for configuration: QuickEntryFixedWidgetIntent, in context: Context) async -> Timeline<QuickEntryEntry> {
        let nextUpdate = Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date()
        return Timeline(entries: [.placeholder], policy: .after(nextUpdate))
    }
}

// MARK: - Azulejo

/// Una acción de entrada rápida: el destino, su icono, su texto y su relleno. Los rellenos son los sólidos de la app
/// que llevan blanco encima con contraste AA (índigo profundo, rosa profundo, turquesa profundo).
enum QuickEntryAction: CaseIterable {
    case manual, voice, image

    var path: String {
        switch self {
        case .manual: return "new-transaction"
        case .voice: return "voice-entry"
        case .image: return "image-entry"
        }
    }

    var systemImage: String {
        switch self {
        case .manual: return "plus"
        case .voice: return "mic.fill"
        case .image: return "camera.fill"
        }
    }

    var fill: Color {
        switch self {
        case .manual: return WidgetColors.indigoFill
        case .voice: return WidgetColors.pinkFill
        case .image: return WidgetColors.tealFill
        }
    }

    /// El texto del azulejo pequeño: a mano es «Registrar», el nombre del widget.
    var tileTitle: String {
        self == .manual ? String(localized: "widget.quick.title", bundle: .main) : title
    }

    /// La acción con su nombre completo: lo que lee VoiceOver en los botones.
    var title: String {
        switch self {
        case .manual: return String(localized: "widget.ui.newRecord", bundle: .main)
        case .voice: return String(localized: "widget.ui.voiceRecord", bundle: .main)
        case .image: return String(localized: "widget.ui.scanReceipt", bundle: .main)
        }
    }

    /// El texto corto del botón en el tamaño mediano.
    var shortTitle: String {
        switch self {
        case .manual: return String(localized: "widget.quick.manual", bundle: .main)
        case .voice: return String(localized: "widget.quick.voice", bundle: .main)
        case .image: return String(localized: "widget.quick.photo", bundle: .main)
        }
    }
}

/// El azulejo pequeño: el relleno es el fondo del widget (`containerBackground`) y encima, en blanco, el icono en su
/// círculo y el texto. En StandBy y en tintado el sistema quita el relleno, y el contenido sigue leyéndose porque es
/// del primario.
struct QuickEntryTileView: View {
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.showsWidgetContainerBackground) private var showsBackground
    let action: QuickEntryAction

    /// Sin el relleno (StandBy, tintado) el blanco fijo desaparecería sobre un fondo claro: se pasa al primario.
    private var onFill: Color { renderingMode == .fullColor && showsBackground ? .white : .primary }

    var body: some View {
        VStack(alignment: .leading, spacing: WidgetDS.Spacing.none) {
            Image(systemName: action.systemImage)
                .font(WidgetDS.Typography.headline)
                .foregroundStyle(onFill)
                .frame(width: WidgetDS.Icon.badgeLarge, height: WidgetDS.Icon.badgeLarge)
                .background(Circle().fill(onFill.opacity(WidgetDS.Opacity.subtle)))
                .widgetAccentable()

            Spacer(minLength: WidgetDS.Spacing.sm)

            Text(action.tileTitle)
                .font(WidgetDS.Typography.headline)
                .foregroundStyle(onFill)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetURL(WidgetURLHelper.url(for: action.path))
    }
}

/// Las tres maneras de registrar, cada una con su enlace.
private struct QuickEntryButtons: View {
    var body: some View {
        HStack(spacing: WidgetDS.Spacing.sm) {
            ForEach(QuickEntryAction.allCases, id: \.self) { action in
                QuickEntryButton(action: action)
            }
        }
    }
}

private struct QuickEntryHeader: View {
    var body: some View {
        WidgetCardHeader(
            title: String(localized: "widget.quick.title", bundle: .main),
            systemImage: "square.and.pencil",
            tint: WidgetColors.electricIndigo
        )
    }
}

/// El mediano de «Registrar»: las tres maneras de registrar en un solo widget.
struct QuickEntryRowView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: WidgetDS.Spacing.md) {
            QuickEntryHeader()
            QuickEntryButtons()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetURL(WidgetURLHelper.url(for: QuickEntryAction.manual.path))
    }
}

/// El grande de «Registrar»: las tres maneras y, debajo, lo último que se registró, para no repetirlo. Los botones toman el
/// alto que dejan las filas. Sin registros los botones siguen: registrar no necesita datos.
struct QuickEntryLargeView: View {
    let entry: QuickEntryEntry

    var body: some View {
        VStack(alignment: .leading, spacing: WidgetDS.Spacing.md) {
            QuickEntryHeader()
            QuickEntryButtons()
            WidgetPlainLink(destination: MonthSummaryLinks.url("records")) {
                records
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                    .contentShape(Rectangle())
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetURL(WidgetURLHelper.url(for: QuickEntryAction.manual.path))
    }

    private var records: some View {
        VStack(alignment: .leading, spacing: WidgetDS.Spacing.md) {
            Text("widget.quick.latest", bundle: .main)
                .font(WidgetDS.Typography.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            // Siempre `recordLimit` puestos: los que no tienen registro llevan una fila invisible, y así los botones miden
            // lo mismo con uno que con tres (card dz6c).
            ForEach(0..<QuickEntryProvider.recordLimit, id: \.self) { index in
                if index < entry.transactions.count {
                    row(entry.transactions[index])
                } else if let filler = LatestRecordsEntry.placeholder.transactions.first {
                    row(filler)
                        .hidden()
                        .accessibilityHidden(true)
                }
            }
        }
        .overlay {
            if entry.transactions.isEmpty {
                VStack(spacing: WidgetDS.Spacing.xxs) {
                    Text("widget.ui.noRecords", bundle: .main)
                        .font(WidgetDS.Typography.label)
                        .foregroundStyle(.primary)
                    Text("widget.records.emptyHint", bundle: .main)
                        .font(WidgetDS.Typography.caption)
                        .foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)
            }
        }
    }

    private func row(_ transaction: WidgetTransaction) -> some View {
        TransactionRowView(transaction: transaction, displayFormat: entry.currencyDisplayFormat, now: entry.date)
    }
}

/// Un botón del mediano y del grande: relleno sólido con icono y texto en blanco; en tintado, translúcido.
private struct QuickEntryButton: View {
    @Environment(\.widgetRenderingMode) private var renderingMode
    let action: QuickEntryAction

    private var solid: Bool { renderingMode == .fullColor }

    var body: some View {
        Link(destination: MonthSummaryLinks.url(action.path)) {
            VStack(spacing: WidgetDS.Spacing.xs) {
                Image(systemName: action.systemImage)
                    .font(WidgetDS.Typography.headline)
                Text(action.shortTitle)
                    .font(WidgetDS.Typography.labelSmall)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(solid ? Color.white : Color.primary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                RoundedRectangle(cornerRadius: WidgetDS.Radius.md, style: .continuous)
                    .fill(solid ? action.fill : Color.primary.opacity(WidgetDS.Opacity.subtle))
            )
        }
        .accessibilityLabel(Text(action.title))
    }
}

// MARK: - Registrar

struct QuickManualEntryWidgetView: View {
    @Environment(\.widgetFamily) private var family
    var entry: QuickEntryEntry = .placeholder

    var body: some View {
        switch family {
        case .systemLarge: QuickEntryLargeView(entry: entry)
        case .systemMedium: QuickEntryRowView()
        default: QuickEntryTileView(action: entry.action)
        }
    }
}

struct QuickManualEntryWidget: Widget {
    /// El `kind` de cuando se llamaba «Nuevo registro»: cambiarlo borra los que ya están puestos.
    let kind: String = "QuickManualEntryWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: kind,
            intent: QuickEntryWidgetIntent.self,
            provider: QuickEntryProvider()
        ) { entry in
            QuickManualEntryWidgetView(entry: entry)
                .modifier(QuickEntryBackground(action: entry.action))
        }
        .configurationDisplayName("widget.gallery.quickManual")
        .description("widget.gallery.quickManual.desc")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

/// El fondo: el relleno de marca en el pequeño y la tarjeta de siempre en el mediano y el grande (que llevan sus botones
/// de color), todos con la profundidad de `WidgetCardBackground`.
private struct QuickEntryBackground: ViewModifier {
    @Environment(\.widgetFamily) private var family
    let action: QuickEntryAction

    func body(content: Content) -> some View {
        content.containerBackground(for: .widget) {
            WidgetCardBackground(fill: family == .systemSmall ? action.fill : nil)
        }
    }
}

// MARK: - Voice Entry Widget (retirado de la galería de inicio: es una opción de Registrar)

struct QuickVoiceEntryWidgetView: View {
    var body: some View {
        QuickEntryTileView(action: .voice)
    }
}

struct QuickVoiceEntryWidget: Widget {
    let kind: String = "QuickVoiceEntryWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: kind,
            intent: QuickEntryFixedWidgetIntent.self,
            provider: QuickEntryFixedProvider()
        ) { _ in
            QuickVoiceEntryWidgetView()
                .modifier(QuickEntryBackground(action: .voice))
        }
        .configurationDisplayName("widget.gallery.quickVoice")
        .description("widget.gallery.quickVoice.desc")
        .supportedFamilies([.systemSmall])
        .disfavoredLocations([.homeScreen], for: [.systemSmall])
    }
}

// MARK: - Image Entry Widget (retirado de la galería de inicio: es una opción de Registrar)

struct QuickImageEntryWidgetView: View {
    var body: some View {
        QuickEntryTileView(action: .image)
    }
}

struct QuickImageEntryWidget: Widget {
    let kind: String = "QuickImageEntryWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: kind,
            intent: QuickEntryFixedWidgetIntent.self,
            provider: QuickEntryFixedProvider()
        ) { _ in
            QuickImageEntryWidgetView()
                .modifier(QuickEntryBackground(action: .image))
        }
        .configurationDisplayName("widget.gallery.quickImage")
        .description("widget.gallery.quickImage.desc")
        .supportedFamilies([.systemSmall])
        .disfavoredLocations([.homeScreen], for: [.systemSmall])
    }
}

// MARK: - Previews

#Preview("Manual Entry", as: .systemSmall) {
    QuickManualEntryWidget()
} timeline: {
    QuickEntryEntry(date: Date())
}

#Preview("Voice Entry", as: .systemSmall) {
    QuickVoiceEntryWidget()
} timeline: {
    QuickEntryEntry(date: Date())
}

#Preview("Image Entry", as: .systemSmall) {
    QuickImageEntryWidget()
} timeline: {
    QuickEntryEntry(date: Date())
}

#Preview("Three actions", as: .systemMedium) {
    QuickManualEntryWidget()
} timeline: {
    QuickEntryEntry(date: Date())
}

#Preview("Large", as: .systemLarge) {
    QuickManualEntryWidget()
} timeline: {
    QuickEntryEntry(date: Date(), transactions: LatestRecordsEntry.placeholder.transactions)
    QuickEntryEntry(date: Date())
}
