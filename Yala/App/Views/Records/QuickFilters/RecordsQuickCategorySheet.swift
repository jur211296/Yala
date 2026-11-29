//
//  RecordsQuickCategorySheet.swift
//  Yala
//
//  La hoja de «Categoría ▾» en Registros (Jürgen, 15-nov): se elige como en el primer presupuesto del onboarding. Arriba,
//  la rejilla de categorías (`TutorialSelectableTile`, tal cual): tocar una la elige entera o la quita. Debajo, las
//  subcategorías de lo elegido en círculos, para quitar las que no se quieran ver (el paso 2 de ese flujo). Se aplica
//  al cerrar («Listo» o deslizando), de una vez, como «Más filtros»: aplicado a cada toque, el Panel deducía «Gasto» de
//  la primera categoría y lo dejaba puesto al sumar una de ingresos. Lo marcado lo guarda quien presenta la hoja; cómo
//  se escribe en la sesión, `RecordsQuickCategorySelectionLogic`.
//
//  Altura (Jürgen, 23-nov): abre a media altura sin nada elegido y grande con algo elegido, y al elegir una categoría
//  sube a grande para que sus subcategorías se vean (`RecordsQuickCategoryDetentLogic`). La sube la hoja de UIKit
//  (`growsSheetToLarge`): cambiar la `selection` de SwiftUI no mueve una hoja ya presentada (`swiftui-ds.md`).
//

import SwiftData
import SwiftUI
import UIKit

struct RecordsQuickCategorySheet: View {
    let categories: [Category]
    let subcategories: [Subcategory]
    /// Lo marcado, como conjunto de subcategorías (`RecordsQuickCategorySelectionLogic.expanded`).
    @Binding var expanded: Set<PersistentIdentifier>

    @Environment(\.dismiss) private var dismiss
    @Environment(\.usesLargeSheets) private var usesLargeSheets
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selectedDetent: PresentationDetent
    /// La hoja tiene que estar grande: se elige una categoría (o había una al abrir). Bajarla con el dedo lo apaga, para
    /// que la próxima categoría elegida la vuelva a subir.
    @State private var growsToLarge: Bool
    /// La categoría recién elegida: la hoja se desplaza hasta sus subcategorías.
    @State private var revealTarget: PersistentIdentifier?
    @State private var scrollPosition = ScrollPosition(idType: PersistentIdentifier.self)
    /// Cada pedido de desplazamiento la sube: solo cuenta el último (la hoja cambia de alto varias veces al crecer).
    @State private var revealGeneration = 0
    /// Dónde está cada tarjeta y cada grupo de subcategorías dentro del contenido, y cuánto se ve: para parar el
    /// desplazamiento en el borde de una fila (`RecordsQuickCategoryDetentLogic.revealTop`).
    @State private var tileTops: [Int: CGFloat] = [:]
    @State private var groupFrames: [PersistentIdentifier: CGRect] = [:]
    @State private var scrollMetrics: QuickCategoryScrollMetrics?
    /// Aire bajo el último grupo para poder parar en el borde de una fila. Se vacía al no quedar nada elegido.
    @State private var extraBottomRoom: CGFloat = 0
    /// Lo que mide la rejilla a lo ancho: decide si la palabra más larga cabe entera en una tarjeta.
    @State private var gridWidth: CGFloat = 0

    private let sizing = SelectorSheetSizing.mediumFirst
    private static let contentSpace = "records_quick_category_content"
    private typealias Entry = RecordsQuickCategorySelectionLogic.Entry<PersistentIdentifier, PersistentIdentifier>
    private typealias Logic = RecordsQuickCategorySelectionLogic

    init(categories: [Category], subcategories: [Subcategory], expanded: Binding<Set<PersistentIdentifier>>) {
        self.categories = categories
        self.subcategories = subcategories
        _expanded = expanded
        let entries = Self.offered(categories: categories, subcategories: subcategories)
            .map { Self.entry($0.category, $0.subs) }
        let opening = RecordsQuickCategoryDetentLogic.initialDetent(entries, expanded: expanded.wrappedValue)
        _selectedDetent = State(initialValue: opening)
        _growsToLarge = State(initialValue: opening == .large)
    }

    /// Las categorías que se ofrecen: las que tienen alguna subcategoría visible, como la hoja de «Más filtros».
    private var offered: [(category: Category, subs: [Subcategory])] {
        Self.offered(categories: categories, subcategories: subcategories)
    }

    private static func offered(
        categories: [Category], subcategories: [Subcategory]
    ) -> [(category: Category, subs: [Subcategory])] {
        categories.compactMap { category in
            let subs = subcategories.filter { $0.category == category && $0.isVisible }
            return subs.isEmpty ? nil : (category, subs)
        }
    }

    private func entry(_ category: Category, _ subs: [Subcategory]) -> Entry {
        Self.entry(category, subs)
    }

    private static func entry(_ category: Category, _ subs: [Subcategory]) -> Entry {
        Entry(id: category.persistentModelID, subcategories: subs.map(\.persistentModelID))
    }

    var body: some View {
        let expanded = expanded
        let chosen = offered.filter { Logic.isChosen(entry($0.category, $0.subs), in: expanded) }
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.Spacing.lg) {
                    LazyVGrid(
                        columns: Array(
                            repeating: GridItem(.flexible(), spacing: DS.Spacing.sm),
                            count: gridColumns
                        ),
                        spacing: DS.Spacing.sm
                    ) {
                        ForEach(Array(offered.enumerated()), id: \.element.category.persistentModelID) { index, item in
                            let itemEntry = entry(item.category, item.subs)
                            TutorialSelectableTile(
                                icon: item.category.iconName ?? "tag.fill",
                                color: Color(hex: item.category.colorHex),
                                title: item.category.name,
                                isOn: Logic.isChosen(itemEntry, in: expanded),
                                id: "records_quick_category_tile"
                            ) {
                                chooseCategory(Logic.togglingCategory(itemEntry, in: expanded))
                            }
                            .onGeometryChange(for: CGFloat.self) {
                                $0.frame(in: .named(Self.contentSpace)).minY
                            } action: { tileTops[index] = $0 }
                        }
                    }
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { gridWidth = $0 }

                    if !chosen.isEmpty {
                        Text(L10n.RecordsQuickFilters23.subcategoriesHint)
                            .font(DS.Typography.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)

                        ForEach(chosen, id: \.category.persistentModelID) { item in
                            subcategoryGroup(item.category, item.subs, expanded: expanded)
                                .id(item.category.persistentModelID)
                                .onGeometryChange(for: CGRect.self) {
                                    $0.frame(in: .named(Self.contentSpace))
                                } action: { groupFrames[item.category.persistentModelID] = $0 }
                        }
                    }
                }
                .scrollTargetLayout()
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.vertical, DS.Spacing.lg)
                .coordinateSpace(.named(Self.contentSpace))
                .padding(.bottom, extraBottomRoom)
            }
            .scrollPosition($scrollPosition)
            .onScrollGeometryChange(for: QuickCategoryScrollMetrics.self) { geometry in
                QuickCategoryScrollMetrics(
                    container: geometry.containerSize.height, content: geometry.contentSize.height)
            } action: { _, metrics in scrollMetrics = metrics }
            .onChange(of: revealTarget) { _, target in reveal(target) }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { _ in heightChanged() }
            .yalaScreenBackground(sizing.background(
                selectedDetent: selectedDetent,
                usesLargeSheets: usesLargeSheets,
                dynamicTypeSize: dynamicTypeSize
            ))
            .navigationTitle(L10n.RecordsQuickFilters23.category)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if !expanded.isEmpty {
                        YalaToolbarTextButton(L10n.Filters.allCategories) {
                            DS.Haptic.selection()
                            write([])
                        }
                        .accessibilityIdentifier("records_quick_category_all")
                    }
                }
            }
            .safeAreaBar(edge: .bottom) {
                YalaPrimaryButton(L10n.Action.done) { dismiss() }
                    .accessibilityIdentifier("records_quick_category_done")
                    .padding(.horizontal, DS.Spacing.lg)
                    .padding(.bottom, DS.Spacing.sm)
            }
        }
        .selectorSheetSizing(sizing, selectedDetent: $selectedDetent)
        .onChange(of: selectedDetent) { _, detent in noteDetent(detent) }
        .growsSheetToLarge(when: growsToLarge)
    }

    // MARK: - Subcategorías de lo elegido (el paso 2 del primer presupuesto)

    private func subcategoryGroup(
        _ category: Category, _ subs: [Subcategory], expanded: Set<PersistentIdentifier>
    ) -> some View {
        let color = Color(hex: category.colorHex)
        return VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            Label {
                Text(category.name).font(DS.Typography.subheadline.weight(.semibold))
            } icon: {
                Circle().fill(color).frame(width: 10, height: 10)
            }
            .accessibilityAddTraits(.isHeader)
            LazyVGrid(
                columns: Array(
                    repeating: GridItem(.flexible(), spacing: DS.Spacing.xs),
                    count: TutorialGridColumns.count(4, dynamicTypeSize: dynamicTypeSize)
                ),
                spacing: DS.Spacing.sm
            ) {
                ForEach(subs, id: \.persistentModelID) { sub in
                    RecordsQuickSubcategoryCircle(
                        subcategory: sub,
                        color: color,
                        isOn: expanded.contains(sub.persistentModelID)
                    ) {
                        write(Logic.togglingSubcategory(sub.persistentModelID, in: expanded))
                    }
                }
            }
        }
    }

    private func write(_ newExpanded: Set<PersistentIdentifier>) {
        expanded = newExpanded
        if newExpanded.isEmpty { extraBottomRoom = 0 }
    }

    /// Tocar una tarjeta: si elige una categoría nueva, sus subcategorías salen debajo y la hoja sube a grande.
    private func chooseCategory(_ newExpanded: Set<PersistentIdentifier>) {
        let entries = offered.map { entry($0.category, $0.subs) }
        let grows = RecordsQuickCategoryDetentLogic.growsToLarge(entries, before: expanded, after: newExpanded)
        let chosen = RecordsQuickCategoryDetentLogic.newlyChosen(entries, before: expanded, after: newExpanded)
        write(newExpanded)
        guard grows else { return }
        // La selección de SwiftUI, de acuerdo con la de UIKit: el fondo pasa a `.subtle` con la hoja grande.
        selectedDetent = .large
        growsToLarge = true
        revealTarget = chosen
    }

    /// Desplazarse mientras la hoja crece no hace nada (medido en el simulador: el desplazamiento se pierde si llega antes
    /// de que la hoja tenga su alto final). Por eso se espera a que el alto deje de cambiar; con la hoja ya grande, el
    /// alto no cambia y basta el primer plazo.
    private func reveal(_ target: PersistentIdentifier?) {
        guard target != nil else { return }
        scheduleReveal(after: 0.6)
    }

    private func heightChanged() {
        guard revealTarget != nil else { return }
        scheduleReveal(after: 0.5)
    }

    private func scheduleReveal(after delay: TimeInterval) {
        revealGeneration += 1
        let generation = revealGeneration
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            guard generation == revealGeneration, let target = revealTarget else { return }
            revealTarget = nil
            revealAligned(target)
        }
    }

    /// Baja lo justo para que el grupo quepa entero sobre «Listo» y se para en el borde de una fila: la fila de arriba se
    /// ve entera o no se ve (`RecordsQuickCategoryDetentLogic.revealTop`). Antes bajaba hasta el final y la dejaba medio
    /// tapada por la barra de la hoja. Sin medidas todavía, el grupo al centro, como antes.
    private func revealAligned(_ target: PersistentIdentifier) {
        guard let group = groupFrames[target], let metrics = scrollMetrics else {
            dsWithAnimation(reduceMotion) { scrollPosition.scrollTo(id: target, anchor: .center) }
            return
        }
        // `containerSize` ya viene sin la barra de arriba ni la de «Listo» (medido en el iPhone SE: 519 pt de un marco de
        // 647, con 70 y 58 de barras). Restarlas otra vez bajaba una fila de más.
        let viewport = metrics.container
        let columns = gridColumns
        let top = RecordsQuickCategoryDetentLogic.revealTop(
            rowTops: RecordsQuickCategoryDetentLogic.rowTops(tileTops: tileTops, columns: columns),
            groupTop: group.minY, groupBottom: group.maxY, viewport: viewport, margin: DS.Spacing.sm)
        extraBottomRoom = RecordsQuickCategoryDetentLogic.extraBottomRoom(
            revealTop: top, contentHeight: metrics.content - extraBottomRoom, viewport: viewport, slack: DS.Spacing.xl)
        // Una vuelta después: el aire nuevo tiene que estar en el contenido antes de bajar hasta él.
        DispatchQueue.main.async {
            // `scrollTo(y:)` cuenta desde debajo de la barra de arriba (medido: pedido 162, el borde visible quedó en 162).
            dsWithAnimation(reduceMotion) { scrollPosition.scrollTo(y: top) }
        }
    }

    /// Las columnas de la rejilla: las de siempre, o una menos mientras la palabra más larga de una categoría no quepa
    /// entera en la tarjeta. «Entretenimiento» se partía con guion en el iPhone SE a tamaño normal («Entretenimien-to»).
    private var gridColumns: Int {
        QuickCategoryGridFit.columns(
            base: TutorialGridColumns.count(3, dynamicTypeSize: dynamicTypeSize),
            longestWordWidth: longestWordWidth,
            gridWidth: gridWidth,
            spacing: DS.Spacing.sm,
            tilePadding: DS.Spacing.sm)
    }

    /// Lo que mide la palabra más larga de los nombres ofrecidos con la letra de la tarjeta (`caption` seminegrita) en el
    /// tamaño de texto de la persona.
    private var longestWordWidth: CGFloat {
        let base = UIFont.preferredFont(
            forTextStyle: .caption1,
            compatibleWith: UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(dynamicTypeSize)))
        let font = UIFont.systemFont(ofSize: base.pointSize, weight: .semibold)
        return QuickCategoryGridFit.longestWordWidth(in: offered.map(\.category.name)) { word in
            ceil((word as NSString).size(withAttributes: [.font: font]).width)
        }
    }

    /// Bajada a media altura con el dedo: la próxima categoría elegida la vuelve a subir.
    private func noteDetent(_ detent: PresentationDetent) {
        if detent != .large { growsToLarge = false }
    }
}

/// Un círculo de subcategoría: el del paso 2 del primer presupuesto (`FirstBudgetFlowView.subcategoryCircle`, que es
/// privado allí), con el mismo dibujo. Marcado: relleno del color de la categoría y ✓.
private struct RecordsQuickSubcategoryCircle: View {
    let subcategory: Subcategory
    let color: Color
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button {
            DS.Haptic.selection()
            action()
        } label: {
            VStack(spacing: DS.Spacing.xxs) {
                Image(systemName: subcategory.iconName ?? "circle.fill")
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(isOn ? Color.white : color)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(isOn ? color : color.opacity(0.15)))
                    .overlay(alignment: .topTrailing) {
                        if isOn {
                            Image(systemName: "checkmark.circle.fill")
                                .font(DS.Typography.caption)
                                .foregroundStyle(.white, color)
                                .offset(x: 4, y: -4)
                        }
                    }
                    .accessibilityHidden(true)
                Text(subcategory.name)
                    .font(DS.Typography.captionSmall)
                    .foregroundStyle(isOn ? .primary : .secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("records_quick_subcategory")
    }
}

/// Lo que mide el desplazamiento de la hoja de «Categoría ▾»: el alto que se ve entre la barra de arriba y la de «Listo»
/// (`containerSize` ya viene sin ellas) y el alto del contenido. Sin el desplazamiento a propósito: cambiaría en cada
/// fotograma y repintaría la hoja mientras se mueve.
private struct QuickCategoryScrollMetrics: Equatable {
    let container: CGFloat
    let content: CGFloat
}

/// Cuántas columnas caben sin partir una palabra con guion. Con la tarjeta más estrecha que la palabra más larga, iOS la
/// parte («Entretenimien-to»); con una columna menos la palabra cabe entera, y el nombre pasa a dos líneas por palabras.
nonisolated enum QuickCategoryGridFit {
    /// `base`: las columnas de siempre para el tamaño de texto. Sin ancho medido aún, `base`. Nunca menos de una.
    static func columns(base: Int, longestWordWidth: CGFloat, gridWidth: CGFloat, spacing: CGFloat,
                        tilePadding: CGFloat) -> Int {
        guard gridWidth > 0, base > 1 else { return max(1, base) }
        var columns = base
        while columns > 1 {
            let tile = (gridWidth - spacing * CGFloat(columns - 1)) / CGFloat(columns)
            if longestWordWidth <= tile - 2 * tilePadding { break }
            columns -= 1
        }
        return columns
    }

    /// La palabra más larga de todos los nombres, medida con `width`.
    static func longestWordWidth(in names: [String], width: (String) -> CGFloat) -> CGFloat {
        names
            .flatMap { $0.split(whereSeparator: { $0.isWhitespace || $0 == "-" || $0 == "/" }) }
            .map { width(String($0)) }
            .max() ?? 0
    }
}
