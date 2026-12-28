//
//  WidgetInfoSheet.swift
//  Yala
//
//  Sheet pedagógica para widgets del Panel. Solo explica (UX 2.2 · L3-7, opción B): el selector de tamaño y su
//  botón de guardar salieron de aquí —quien venía a entender acababa cambiando el widget— y el tamaño se cambia en
//  el menú de cuadrícula de la sección (`PanelSectionPreferencesSheet`). Arriba, una línea con los números de la
//  persona cuando el widget tiene un dato que contar.
//
//  Con la mascota encendida, la hoja empieza con la Gota que habla («Te explico qué te muestra <widget> y cómo leerlo»,
//  opción 3A de la revisión profunda de la mascota, card YAL-621); apagada, como siempre. Se abre también desde
//  Estadísticas, así que la Gota sale en las dos.
//

import SwiftUI

struct WidgetInfoSheet<Preview: View>: View {
    let kind: WidgetInfoKind
    /// `nil` cuando se invoca fuera del Panel — el sheet omite el segmented
    /// de tamaño, la preview interactiva y el botón Save; muestra solo
    /// chips + Q&A. En el Panel el VM se usa para leer/persistir el tamaño.
    var viewModel: PanelViewModel? = nil
    @ViewBuilder let previewContent: (WidgetSize) -> Preview

    @Environment(\.dismiss) private var dismiss
    @Environment(AppPreferences.self) private var appPreferences
    /// El tamaño con el que el widget está hoy en el Panel: la vista previa lo enseña así.
    @State private var shownSize: WidgetSize = .small
    @State private var contentWidth: CGFloat = 0

    private var content: WidgetInfoContent {
        .content(for: kind, isExpensesOnlyMode: SessionState.shared.isExpensesOnlyMode)
    }
    private var widgetType: WidgetType? { kind.widgetType }
    /// La vista previa y la línea con sus números solo aplican cuando el kind mapea a un WidgetType del Panel y se
    /// pasó un viewModel.
    private var isInPanel: Bool { viewModel != nil && widgetType != nil }
    /// El ojo del Panel (`AmountPrivacy`) vale también aquí: la ayuda no es un detalle que la persona pidió ver
    /// (revisión por vistas 2.3, PN-7). Se lee de la preferencia y no del entorno porque esta hoja también se abre desde
    /// el ▦ de la sección, que cuelga fuera del scroll del Panel y no hereda `amountsHidden`.
    private var masksAmounts: Bool { isInPanel && appPreferences.panelAmountsHidden }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.Spacing.md) {
                    if AyudaConGota.ayudaLlevaGota(muestraMascota: appPreferences.muestraMascota(en: .ayuda)) {
                        GotaQueHabla(sitio: .ayuda, dice: AyudaConGota.widget(kind.title))
                            .accessibilityIdentifier("widget_info_gota")
                    }
                    if isInPanel {
                        previewBox
                    }
                    if let shown = personalLine(showing: { AmountPrivacy.text($0, hidden: masksAmounts) }) {
                        yourDataBlock(
                            shown,
                            spoken: personalLine(showing: { AmountPrivacy.spoken($0, hidden: masksAmounts) }) ?? shown
                        )
                    }
                    chipsRow
                    sectionsBlock
                }
                .padding(.horizontal, DS.Spacing.xl)
                .padding(.vertical, DS.Spacing.lg)
                .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { width in
                    contentWidth = width
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            // Fuera del Panel iOS pinta su glass nativo del sheet (sin gradient
            // propio; plano si la ventana la agranda); en el Panel se mantiene el `PanelBackgroundView`.
            .yalaScreenBackground(isInPanel ? .subtle : .partialSheet)
            .navigationTitle(kind.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(
                        systemName: "xmark",
                        label: L10n.Accessibility.close
                    ) {
                        dismiss()
                    }
                    .accessibilityIdentifier("widget_info_close")
                }
            }
        }
        // Panel necesita `.large` (preview). Fuera (chips + Q&A) entra en `.medium`, salvo en una ventana ancha, que la
        // agranda (lote L27).
        .yalaSheetDetents(isInPanel ? [.large] : [.medium])
        .presentationDragIndicator(.visible)
        .task(id: kind) {
            // La vista previa enseña el widget con el tamaño que tiene hoy en el Panel. Fuera del Panel
            // (viewModel == nil o kind sin widgetType), no hay tamaño que cargar.
            guard let viewModel, let widgetType else { return }
            shownSize = viewModel.widgetSize(widgetType)
        }
        // Sin nada que guardar, la hoja siempre está «limpia»: una foto compartida puede cerrarla.
        .modifier(PanelWidgetInfoSharedPhotoClose(
            isInPanelWindow: viewModel != nil,
            isClean: true,
            dismiss: { dismiss() }
        ))
    }

    /// Small se renderiza al ~50% del ancho disponible para emular la
    /// apariencia half-pair del grid del Panel; medium/large ocupan ancho
    /// completo. `.allowsHitTesting(false)` centraliza el invariante "preview
    /// no acepta gestos" — sin esto, taps filtrarían el Panel real por debajo.
    private var previewBox: some View {
        WidgetInfoPreviewBox(isSmall: shownSize == .small, availableWidth: contentWidth) {
            previewContent(shownSize)
                .environment(\.isWidgetPreviewMode, true)
                .environment(\.amountsHidden, masksAmounts)
                .environment(appPreferences)
        }
    }

    @ViewBuilder
    private var chipsRow: some View {
        FlowLayout(spacing: DS.Spacing.sm) {
            ForEach(content.chips(shownSize)) { chip in
                WidgetInfoChipView(chip: chip)
            }
        }
    }

    @ViewBuilder
    private var sectionsBlock: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.lg) {
            ForEach(content.sections(shownSize)) { section in
                VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                    Text(section.question)
                        .font(DS.Typography.headline)
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(section.answer)
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    // MARK: - Con tus datos (UX 2.2 · L3-7, opción B)

    /// `spoken` es lo que lee VoiceOver: con los montos ocultos dice «Monto oculto» en vez de deletrear la máscara.
    private func yourDataBlock(_ text: String, spoken: String) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            Text(L10n.Panel.WidgetInfo.YourData.title)
                .font(DS.Typography.headline)
                .foregroundStyle(.primary)
            Text(text)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(spoken)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("widget_info_your_data")
    }

    /// Lo que el widget dice HOY con los datos de la persona, o `nil` si no hay un dato que contar (sin movimientos,
    /// o un widget cuya ayuda genérica ya basta). Cada monto pasa por `showing` ya formateado: así la misma frase sale
    /// con la cifra, con la máscara del ojo o con «Monto oculto» para VoiceOver.
    private func personalLine(showing: (String) -> String) -> String? {
        guard let viewModel, isInPanel else { return nil }
        let currency = viewModel.defaultCurrencyCode
        // La marca de aproximado viaja con el número, como en el resto del Panel.
        func money(_ value: Double, isEstimate: Bool = false) -> String {
            showing(appPreferences.currency(value, currencyCode: currency, isEstimate: isEstimate))
        }
        switch kind {
        case .trend:
            guard !viewModel.accounts.isEmpty else { return nil }
            return L10n.Panel.WidgetInfo.YourData.trend(
                money(viewModel.panelTotalBalance, isEstimate: viewModel.panelTotalBalanceIsApproximate)
            )
        case .cashFlow:
            let period = viewModel.heroPeriodWidget
            guard period.income != 0 || period.expense != 0 else { return nil }
            return L10n.Panel.WidgetInfo.YourData.cashFlow(
                income: money(period.income, isEstimate: period.incomeApproximate),
                expense: money(period.expense, isEstimate: period.expenseApproximate)
            )
        case .categoriesPie, .topCategories:
            // La mayor categoría REAL: «Sin categoría» suma en el desglose pero no se nombra como categoría.
            guard let top = viewModel.categoriesWidget.topSpendingCategories.first(where: { !$0.isUncategorized && $0.amount > 0 })
            else { return nil }
            return L10n.Panel.WidgetInfo.YourData.topSpending(name: top.name, amount: money(top.amount))
        case .subcategoriesPie, .topSubcategories:
            // Ídem: la fila «Sin categoría» del ranking de subcategorías es la única sin categoría padre.
            guard let top = viewModel.subcategoriesWidget.topSubcategories.first(where: { !$0.isUncategorized && $0.amount > 0 })
            else { return nil }
            return L10n.Panel.WidgetInfo.YourData.topSpending(name: top.subcategoryName, amount: money(top.amount))
        case .tagsPie:
            guard let top = viewModel.tagsWidget.topTags.first, top.amount != 0 else { return nil }
            return L10n.Panel.WidgetInfo.YourData.topTag(name: top.tag.name, amount: money(abs(top.amount)))
        case .scheduledPayments:
            let data = viewModel.scheduledPaymentsWidget
            guard data.activeCount > 0 else { return nil }
            let month = L10n.Panel.WidgetInfo.YourData.scheduled(
                total: money(data.monthlyTotal, isEstimate: data.totalIsEstimate), pending: data.pendingCount)
            // Nada este mes: también el próximo, aunque caiga el mes que viene, como el widget (opción 1 de Jürgen,
            // 25-nov-2026).
            guard data.monthlyTotal == 0, let next = data.upcomingPayments.first(where: { !$0.isIncome }) else { return month }
            let date = next.dueDate.formatted(Date.FormatStyle(locale: AppLocale.current).day().month(.wide))
            return month + " " + L10n.Panel.WidgetInfo.YourData.scheduledNext(name: next.name, date: date)
        case .weekdayBar:
            guard let top = viewModel.weekdayWidget.weekdaySpending.max(by: { $0.average < $1.average }),
                  top.average > 0 else { return nil }
            var calendar = Calendar(identifier: .gregorian)
            calendar.locale = AppLocale.current
            let symbols = calendar.weekdaySymbols
            guard (1...symbols.count).contains(top.weekday) else { return nil }
            return L10n.Panel.WidgetInfo.YourData.weekday(symbols[top.weekday - 1])
        case .budgets, .recentRecords, .exchangeRate, .expensesByNeed, .sankey:
            return nil
        }
    }
}

/// La caja de la vista previa: mide lo que mide el widget. Hasta el 22-dic-2026 llevaba un alto fijo por tipo (280, 320
/// o 380 pt) y no recortaba: un widget más alto se pintaba centrado y pisaba la burbuja de la Gota y «Con tus datos»
/// (Jürgen, build 7). Pide el alto natural, que es el que el widget toma en el scroll del Panel.
///
/// La miniatura pequeña topa su letra en `letraMaximaPequena`: esa tarjeta mide 192 pt fijos (`WidgetSize.smallHeight`) y
/// con texto más grande su contenido se sale de ella (medido el 22-dic-2026: «Necesidades» y «Top subcategorías», ya con
/// `xxxLarge`). Lo que hay que leer está debajo, al tamaño pedido.
struct WidgetInfoPreviewBox<Content: View>: View {
    let isSmall: Bool
    let availableWidth: CGFloat
    @ViewBuilder let content: () -> Content

    static var letraMaximaPequena: DynamicTypeSize { .xLarge }

    var body: some View {
        let smallWidth = max(0, availableWidth * 0.5)
        content()
            .dynamicTypeSize(...(isSmall ? Self.letraMaximaPequena : .accessibility5))
            .frame(width: isSmall && smallWidth > 0 ? smallWidth : nil)
            .fixedSize(horizontal: false, vertical: true)
            .allowsHitTesting(false)
            .frame(maxWidth: .infinity)
    }
}

/// El «?» de un widget del Panel se cierra solo si llega una foto compartida y no hay un tamaño cambiado por guardar
/// (`SharedPhotoPanelSheetLogic`). Publica si está abierto y sin cambios (`SceneNavigation.isCleanPanelWidgetInfoVisible`)
/// y atiende la petición de cierre de `PanelShell`. Fuera del Panel (Estadísticas) no hace nada: esa hoja es de otra
/// pestaña y espera.
private struct PanelWidgetInfoSharedPhotoClose: ViewModifier {
    let isInPanelWindow: Bool
    let isClean: Bool
    let dismiss: () -> Void
    @Environment(SceneNavigation.self) private var navigation

    func body(content: Content) -> some View {
        content
            .onChange(of: isClean, initial: true) { _, clean in publish(clean) }
            .onChange(of: navigation.panelWidgetInfoCloseRequest) { _, _ in closeIfClean() }
            .onDisappear { if isInPanelWindow { navigation.isCleanPanelWidgetInfoVisible = false } }
    }

    private func publish(_ clean: Bool) {
        guard isInPanelWindow else { return }
        navigation.isCleanPanelWidgetInfoVisible = clean
    }

    private func closeIfClean() {
        guard isInPanelWindow, isClean else { return }
        dismiss()
    }
}
