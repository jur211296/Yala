//
//  BudgetsWidget.swift
//  Yala
//
//  Widget displaying top budgets in PanelView
//

import SwiftData
import SwiftUI
import UIKit

struct BudgetsWidget: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppPreferences.self) private var appPreferences
    /// «Ocultar montos» del Panel (`AmountPrivacy`).
    @Environment(\.amountsHidden) private var amountsHidden

    let budgets: [BudgetSummary]
    let currencyCode: String

    /// True if user has budgets but none are marked as favorite
    var hasBudgetsButNoFavorites: Bool = false

    /// Currently selected budget ID for highlighting
    var selectedBudgetID: PersistentIdentifier?

    // Interaction callbacks
    var onSelectBudget: ((Budget) -> Void)?
    var onShowMore: (() -> Void)?
    var onEditFavorites: (() -> Void)?

    // Layout variants
    enum CardSize {
        case small   // PP2-06b: Top 2, half-pair 192pt
        case medium  // Top 3
        case large   // Top 5
    }

    var size: CardSize = .medium

    /// Slot pedagógico opcional inyectado en el header (Panel Polish #2).
    var headerInfoButton: AnyView? = nil

    /// Cuánto de lo gastado de cada presupuesto salió de una tasa aproximada (`PanelViewModel
    /// .budgetSpentApproximateMagnitudes`). Cada fila decide su «≈» con `BudgetsViewModel.rowApproximateMarks`.
    var spentApproximateMagnitudes: [PersistentIdentifier: Double] = [:]

    private func approximateMarks(for summary: BudgetSummary) -> (spent: Bool, remaining: Bool) {
        BudgetsViewModel.rowApproximateMarks(
            limit: summary.limit, spent: summary.spent,
            approximateMagnitude: spentApproximateMagnitudes[summary.budget.persistentModelID] ?? 0,
            limitApproximateMagnitude: summary.limitResult?.magnitudAproximada ?? 0)
    }

    private var limit: Int {
        switch size {
        case .small: return 2
        case .medium: return 3
        case .large: return 5
        }
    }

    var body: some View {
        // La pequeña mide como mínimo el alto de su pareja y crece si su contenido lo pide (nombres de dos líneas, el
        // monto excedido en dos, texto grande). Con el alto fijo, lo que sobraba se repartía arriba y abajo y el par del
        // Panel lo recortaba: borde superior cortado y «Elegir cuáles» al ras del fondo (pulido de 2.3, 29-nov-2026).
        SmallCardMinHeightLayout(minHeight: size == .small ? WidgetSize.smallHeight : nil) {
            Group {
                if size == .small {
                    smallCardContent
                } else {
                    VStack(alignment: .leading, spacing: DS.Spacing.md) {
                        headerSection
                        if budgets.isEmpty {
                            emptyState
                        } else {
                            budgetsList
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .panelCard(small: size == .small)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("panel_budgets_card")
    }

    // MARK: - Header

    private var headerSection: some View {
        HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.xs) {
            Text(L10n.WidgetType.budgets)
                .font(DS.Typography.subheadlineEmphasized)
                .foregroundStyle(.primary)
                .lineLimit(1)

            WidgetHeaderInfoSlot(
                injected: headerInfoButton,
                legacyTitle: L10n.WidgetType.budgets,
                legacyMessage: L10n.Widget.Hint.budgets
            )

            Spacer()

            if !budgets.isEmpty, let onEditFavorites {
                if hasBudgetsButNoFavorites {
                    // Sin favoritos salen los dos más cerca de su límite; el enlace dice que se pueden elegir (UX 2.2 · L9-10).
                    chooseWhichButton(onEditFavorites)
                } else {
                    Button {
                        onEditFavorites()
                    } label: {
                        Image(systemName: "star")
                            .font(DS.Typography.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L10n.Settings.budgetsFavorites)
                }
            }

        }
    }

    /// «Elegir cuáles»: abre la pantalla de favoritos.
    private func chooseWhichButton(_ action: @escaping () -> Void) -> some View {
        Button {
            DS.Haptic.light()
            action()
        } label: {
            Text(L10n.UXL9.chooseWhich)
                .font(DS.Typography.labelSmall)
                .foregroundStyle(.thAccentText)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("panel_budgets_choose_which")
    }

    // MARK: - Budgets List

    private var budgetsList: some View {
        VStack(spacing: DS.Spacing.lg) {
            let displayedBudgets = Array(budgets.prefix(limit))

            ForEach(displayedBudgets) { summary in
                let isSelected = selectedBudgetID == summary.budget.persistentModelID
                let isAnySelected = selectedBudgetID != nil
                let shouldDim = isAnySelected && !isSelected

                Button {
                    DS.Haptic.selection()
                    onSelectBudget?(summary.budget)
                } label: {
                    BudgetWidgetRow(
                        summary: summary,
                        currencyCode: currencyCode,
                        approximateMarks: approximateMarks(for: summary)
                    )
                    .contentShape(Rectangle())
                    .opacity(shouldDim ? 0.3 : 1.0)
                }
                .buttonStyle(.plain)
            }
        }
        // El presupuesto elegido queda y los demás se atenúan animados (card C2). Implícita: en el Panel un
        // `withAnimation` no anima.
        .dsAnimation(DS.Animation.selection, value: selectedBudgetID, reduceMotion: reduceMotion)
    }

    // MARK: - Empty State

    private var emptyState: some View {
        if hasBudgetsButNoFavorites {
            YalaEmptyState(
                icon: "star",
                title: L10n.Budgets.Widget.noFavoritesTitle,
                message: L10n.Budgets.Widget.noFavoritesMessage,
                actionTitle: onEditFavorites != nil ? L10n.Budgets.Widget.selectFavorites : nil,
                action: onEditFavorites,
                style: .widget
            )
        } else {
            YalaEmptyState(
                icon: "chart.pie.fill",
                title: L10n.Budgets.emptyTitle,
                message: L10n.Budgets.emptyMessage,
                style: .widget
            )
        }
    }

    // MARK: - Small Layout (PP2-06b)

    private var smallCardContent: some View {
        Group {
            if budgets.isEmpty {
                smallEmptyState
            } else {
                let visibleBudgets: [BudgetSummary] = budgets
                // Con el enlace abajo, los huecos van más justos para que dos filas de una línea quepan en el alto de
                // la pareja; sin él, los de siempre.
                let showsChooseWhich = hasBudgetsButNoFavorites && onEditFavorites != nil

                VStack(alignment: .leading, spacing: 0) {
                    VStack(alignment: .leading, spacing: showsChooseWhich ? DS.Spacing.md : DS.Spacing.lg) {
                        PanelSmallWidgetHeader(
                            title: L10n.WidgetType.budgets,
                            accessibilityLabel: L10n.Panel.seeMoreHintBudgets,
                            action: onShowMore,
                            headerInfoButton: headerInfoButton
                        )
                        VStack(alignment: .leading, spacing: showsChooseWhich ? DS.Spacing.sm : DS.Spacing.md) {
                            ForEach(Array(visibleBudgets.prefix(2))) { summary in
                                smallBudgetRow(for: summary)
                            }
                        }
                    }

                    // Sin favoritos, los dos más cerca de su límite y el enlace para elegirlos (UX 2.2 · L9-10). Va al
                    // fondo de la tarjeta; antes el `Spacer` sumaba dos huecos de más y el contenido no cabía.
                    if hasBudgetsButNoFavorites, let onEditFavorites {
                        Spacer(minLength: DS.Spacing.sm)
                        chooseWhichButton(onEditFavorites)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
        // El mismo tope que su pareja (Pagos planificados): en media columna, pasado AX1 el título salía «Pr e…» y el
        // monto se partía con guion («Te pa-sas por») o encogía a la mitad. La tarjeta sigue creciendo hasta AX1.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    @ViewBuilder
    private func smallBudgetRow(for summary: BudgetSummary) -> some View {
        let color = Color(hex: summary.color)
        let clampedPercentage = max(0, min(100, summary.percentage))
        let isSelected = selectedBudgetID == summary.budget.persistentModelID
        let isAnySelected = selectedBudgetID != nil
        let shouldDim = isAnySelected && !isSelected

        Button {
            DS.Haptic.selection()
            onSelectBudget?(summary.budget)
        } label: {
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                // Línea 1: ícono + nombre
                HStack(spacing: DS.Spacing.sm) {
                    ZStack {
                        Circle()
                            .fill(color)
                            .frame(width: 28, height: 28)

                        Image(systemName: summary.icon)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white)
                            .accessibilityHidden(true)
                    }

                    // Hasta dos líneas: en media columna «Mascotas y animales» salía «Mascotas y anima…» (observación
                    // del iPhone 14, 25-nov-2026).
                    Text(summary.budget.name)
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)

                    Spacer(minLength: 0)
                }

                // Línea 2: barra (28pt fijo, alineada con el ícono) + monto + %
                HStack(spacing: DS.Spacing.sm) {
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(color.opacity(0.15))

                        Capsule()
                            .fill(color)
                            .frame(width: max(0, 28 * CGFloat(clampedPercentage / 100.0)))
                    }
                    .frame(width: 28, height: 6)

                    // Lo que queda, con su rótulo (UX 2.2 · L9-10): antes era lo gastado, sin decir que lo era. La forma
                    // que cabe la elige `SmallRemainingText`.
                    let remaining = BudgetRemainingLogic.remaining(limit: summary.limit, spent: summary.spent)
                    let isOver = BudgetRemainingLogic.isOver(limit: summary.limit, spent: summary.spent)
                    let label = isOver ? L10n.UXL9.overLabel : L10n.UXL9.remainingLabel
                    let remainingIsEstimate = approximateMarks(for: summary).remaining
                    let figure = AmountPrivacy.text(
                        appPreferences.currency(abs(remaining), currencyCode: summary.budget.currencyCode,
                                                isEstimate: remainingIsEstimate),
                        hidden: amountsHidden)
                    let wholeFigure = AmountPrivacy.text(
                        CurrencyFormattingHelper.currency(
                            abs(remaining), decimals: 0,
                            identifier: appPreferences.currencyIdentifier(for: summary.budget.currencyCode),
                            forceSign: false, isEstimate: remainingIsEstimate),
                        hidden: amountsHidden)
                    SmallRemainingText(label: label, figure: figure, wholeFigure: wholeFigure)
                        .foregroundStyle(isOver ? Color.overBudgetText : Color.secondary)
                }
            }
        }
        .buttonStyle(.plain)
        .contentShape(Rectangle())
        .opacity(shouldDim ? 0.3 : 1.0)
    }

    @ViewBuilder
    private var smallEmptyState: some View {
        if hasBudgetsButNoFavorites {
            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                PanelSmallWidgetHeader(
                    title: L10n.WidgetType.budgets,
                    accessibilityLabel: L10n.Panel.seeMoreHintBudgets,
                    action: onEditFavorites
                )
                VStack(spacing: DS.Spacing.xs) {
                    Image(systemName: "star")
                        .font(.title3)
                        .foregroundStyle(DS.Semantic.favoriteIcon)
                    Text(L10n.Budgets.Widget.noFavoritesTitle)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .contentShape(Rectangle())
            .onTapGesture { onEditFavorites?() }
        } else {
            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                PanelSmallWidgetHeader(
                    title: L10n.WidgetType.budgets,
                    accessibilityLabel: L10n.Panel.seeMoreHintBudgets,
                    action: onShowMore
                )
                VStack(spacing: DS.Spacing.xs) {
                    Image(systemName: "chart.pie.fill")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                    Text(L10n.Budgets.emptyTitle)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}

// MARK: - Alto de la tarjeta pequeña

/// La tarjeta pequeña mide como mínimo `minHeight` (el alto de su pareja en el Panel) y, si su contenido pide más, lo que
/// pida. Al colocarla le propone el alto final: así el `Spacer` que baja «Elegir cuáles» y el centrado del vacío siguen
/// funcionando con el mínimo. Sin mínimo (mediana y grande), se mide y se coloca como siempre.
struct SmallCardMinHeightLayout: Layout {
    let minHeight: CGFloat?
    /// Sin esto se queda en el mínimo (o en el alto de su pareja) aunque su contenido pida más.
    var growsWithContent = true

    /// El tamaño ideal de la tarjeta para cada ancho que le propusieron. Medirla recorre todo su contenido, y el Panel se
    /// lo preguntaba varias veces por pasada, también oculto (YAL-913). SwiftUI llama a `updateCache` en cuanto cambia el
    /// contenido, y ahí se vacía.
    struct Medidas {
        fileprivate(set) var ideales: [CGFloat?: CGSize] = [:]
    }

    func makeCache(subviews: Subviews) -> Medidas { Medidas() }

    func updateCache(_ cache: inout Medidas, subviews: Subviews) { cache.ideales.removeAll() }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Medidas) -> CGSize {
        guard let card = subviews.first else { return .zero }
        guard let minHeight else { return card.sizeThatFits(proposal) }
        // Si la fila del par le propone más alto (su pareja crece con el texto grande), lo llena: así las dos miden igual.
        let offered = proposal.height.flatMap { $0.isFinite ? $0 : nil } ?? 0
        // Con el texto normal el alto no depende del contenido: no hay nada que medir.
        if !growsWithContent, let width = proposal.width {
            return CGSize(width: width, height: max(minHeight, offered))
        }
        let ideal = ideal(of: card, width: proposal.width, cache: &cache)
        return CGSize(width: proposal.width ?? ideal.width, height: growsWithContent ? max(minHeight, ideal.height, offered) : max(minHeight, offered))
    }

    private func ideal(of card: LayoutSubview, width: CGFloat?, cache: inout Medidas) -> CGSize {
        if let medida = cache.ideales[width] { return medida }
        let medida = card.sizeThatFits(ProposedViewSize(width: width, height: nil))
        cache.ideales[width] = medida
        return medida
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Medidas) {
        guard let card = subviews.first else { return }
        card.place(at: bounds.origin, proposal: ProposedViewSize(width: bounds.width, height: bounds.height))
    }
}

extension View {
    /// El alto de una tarjeta pequeña del Panel: como mínimo `WidgetSize.smallHeight` y, con texto grande, lo que pida su
    /// contenido, sin pasar de la letra AX1: el tope que ya llevaban Presupuestos y Pagos planificados (en media columna,
    /// más grande parte las palabras). Con el texto normal mide lo de siempre, salvo que `growsAtNormalText` diga que su
    /// contenido tampoco cabe ahí. Va detrás del fondo de la tarjeta. En los demás tamaños no hace nada.
    @ViewBuilder
    func smallCardMinHeight(_ isSmall: Bool = true, growsAtNormalText: Bool = false) -> some View {
        if isSmall {
            SmallCardMinHeight(growsAtNormalText: growsAtNormalText) { self }
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        } else {
            self
        }
    }
}

private struct SmallCardMinHeight<Card: View>: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let growsAtNormalText: Bool
    @ViewBuilder let card: Card

    var body: some View {
        SmallCardMinHeightLayout(
            minHeight: WidgetSize.smallHeight, growsWithContent: growsAtNormalText || dynamicTypeSize > .large
        ) { card }
    }
}

// MARK: - «Te pasaste por» de la fila pequeña

/// Qué forma del «Te quedan / Te pasaste por» cabe en la fila de la tarjeta pequeña (pulido de 2.3, 29-nov-2026): la
/// cifra entera en una línea; si no, sin decimales en una línea; y si tampoco, el rótulo arriba y la cifra entera debajo.
/// «Te pasaste por S/ 846....» se cortaba, y bajar siempre a dos líneas hacía la tarjeta más alta que su pareja.
nonisolated enum BudgetSmallRemainingFit: Equatable {
    case full
    case whole
    case twoLines

    /// Lo que encoge la línea antes de cambiar de forma: el mismo de siempre.
    static let minimumScale: CGFloat = 0.7
    /// En dos líneas, lo que puede encoger la cifra antes de cortarse (texto de accesibilidad en media columna).
    static let lastResortScale: CGFloat = 0.5

    /// `fullWidth` y `wholeWidth`: lo que mide cada línea sin encoger. Sin ancho medido aún, la de siempre.
    static func choice(fullWidth: CGFloat, wholeWidth: CGFloat, available: CGFloat) -> BudgetSmallRemainingFit {
        guard available > 0 else { return .full }
        if fullWidth * minimumScale <= available { return .full }
        if wholeWidth * minimumScale <= available { return .whole }
        return .twoLines
    }
}

/// El texto de la fila pequeña en la forma que cabe. Mide su hueco y lo que ocuparía cada línea con la fuente del
/// tamaño de texto de la persona. VoiceOver lee siempre la cifra entera.
private struct SmallRemainingText: View {
    let label: String
    let figure: String
    let wholeFigure: String

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var available: CGFloat = 0

    var body: some View {
        let font = UIFont.preferredFont(
            forTextStyle: .caption1,
            compatibleWith: UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(dynamicTypeSize)))
        let fit = BudgetSmallRemainingFit.choice(
            fullWidth: width(of: "\(label) \(figure)", font: font),
            wholeWidth: width(of: "\(label) \(wholeFigure)", font: font),
            available: available)
        Group {
            switch fit {
            case .full:
                oneLine("\(label) \(figure)")
            case .whole:
                oneLine("\(label) \(wholeFigure)")
            case .twoLines:
                // Con texto grande: el rótulo parte en las líneas que necesite y la cifra va entera si cabe encogida;
                // si no, sin decimales, y como último recurso encoge más antes de cortarse.
                let figureFits = width(of: figure, font: font) * BudgetSmallRemainingFit.minimumScale <= available
                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: label)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(verbatim: figureFits ? figure : wholeFigure)
                        .lineLimit(1)
                        .minimumScaleFactor(BudgetSmallRemainingFit.lastResortScale)
                }
            }
        }
        .font(DS.Typography.caption)
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { available = $0 }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(label) \(figure)"))
    }

    private func oneLine(_ text: String) -> some View {
        Text(verbatim: text)
            .lineLimit(1)
            .minimumScaleFactor(BudgetSmallRemainingFit.minimumScale)
    }

    private func width(of text: String, font: UIFont) -> CGFloat {
        ceil((text as NSString).size(withAttributes: [.font: font]).width)
    }
}
