//
//  ListDetailSplit.swift
//  Yala
//
//  Lista y detalle: un único `NavigationSplitView` de dos columnas que en ventana ancha los pone a la vez y en
//  compacta se pliega solo a la pila de siempre (ADR «Yala se adapta por espacio, no por dispositivo»). Lo usan
//  Registros y Planificación. Lo que resuelve aquí, medido en el iPad el 2026-09-29 (`swiftui-ds.md`):
//
//  - la columna de lista con el ancho de un iPhone SE como mínimo (sin tope propio el split la deja en ~280-320 y
//    las filas se rompen), y más ancha con texto de accesibilidad (`DS.Adaptive.listColumnWidths`);
//  - la visibilidad en manos del split (`@State`), para que pueda superponer la lista cuando no caben las dos
//    (iPad mini en vertical) y retirarla;
//  - al abrir algo con la lista superpuesta, la retira, para que se vea lo abierto;
//  - en el iPhone Duo abierto en horizontal, la separación de las columnas sobre el pliegue (medido el 2026-10-24: con
//    los 400 de siempre el pliegue caía dentro del detalle, a 455-495 pt);
//  - con la lista flotando encima del detalle vacío (Yala IA abierto al lado), «Elige un…» se centra en lo que la
//    lista deja a la vista (lote L27, medido el 2026-12-15 en el iPad Pro 13: salía cortado por la lista);
//  - lo abierto en el detalle, para que la lista marque su fila (lote L27).
//

import SwiftUI

/// Estado de un `ListDetailSplit`. Es un objeto, y no un closure en el entorno, para que su identidad no cambie
/// en cada render (un closure en `@Entry` invalida a todos los que lo leen en cada actualización).
@MainActor @Observable
final class ListDetailSplitState {
    var columnVisibility: NavigationSplitViewVisibility = .all
    @ObservationIgnored private var splitWidth: CGFloat = 0
    @ObservationIgnored fileprivate var detailWidth: CGFloat = 0
    @ObservationIgnored fileprivate var listWidth: CGFloat = 0

    /// Ventana ancha (split desplegado). La escribe `ListDetailSplit` con el size class de quien lo monta.
    @ObservationIgnored fileprivate var isRegularWidth = false {
        didSet { marksOpenRow = isRegularWidth }
    }

    /// Lo que la lista tapa del detalle por la izquierda cuando flota encima de él (Yala IA abierto al lado: el split
    /// superpone la lista y el detalle mide el split entero). Lado a lado, 0: el sistema ya le da al detalle su área
    /// segura junto a la lista. Lo lee el vacío del detalle para centrarse en lo que queda a la vista.
    private(set) var coveredLeadingWidth: CGFloat = 0

    /// Lo abierto en el detalle (lo anuncia `announcesShownInDetailColumn(id:)`), para que la lista marque su fila.
    private(set) var shownDetailID: AnyHashable?

    /// La lista marca lo abierto solo con las dos columnas a la vez: plegado, lo abierto tapa la lista.
    private(set) var marksOpenRow = false

    fileprivate func refreshCoveredWidth() {
        let covered = ListDetailEmptyInsetLogic.coveredLeadingWidth(
            splitWidth: splitWidth,
            detailWidth: detailWidth,
            listWidth: listWidth,
            listIsShown: columnVisibility != .detailOnly)
        if abs(covered - coveredLeadingWidth) > 0.5 { coveredLeadingWidth = covered }
    }

    fileprivate func columnVisibilityChanged() {
        keepListWhileDetailIsEmpty()
        refreshCoveredWidth()
    }

    fileprivate func listWidthChanged(to width: CGFloat) {
        listWidth = width
        refreshCoveredWidth()
    }

    fileprivate func detailWidthChanged(to width: CGFloat) {
        detailWidth = width
        refreshCoveredWidth()
    }

    func showDetail(id: AnyHashable?) {
        guard let id, shownDetailID != id else { return }
        shownDetailID = id
    }

    func hideDetail(id: AnyHashable?) {
        guard let id, shownDetailID == id else { return }
        shownDetailID = nil
    }

    /// Ancho mínimo legible de la columna de lista: crece con el texto de accesibilidad. Lo escribe `ListDetailSplit`.
    @ObservationIgnored fileprivate var minimumColumnWidth = DS.Adaptive.listColumnMinWidth

    /// Otra ventana (girar, redimensionar, abrir o cerrar Yala IA al lado): la lista vuelve a la vista y el split
    /// decide de nuevo si cabe al lado o encima — salvo que ya no quepa legible junto a lo abierto, y se aparta.
    fileprivate func splitWidthChanged(to newWidth: CGFloat) {
        let changed = splitWidth > 0 && abs(newWidth - splitWidth) > 1
        splitWidth = newWidth
        if changed { columnVisibility = listYields ? .detailOnly : .all }
        refreshCoveredWidth()
    }

    private var listYields: Bool {
        ListDetailOverlayLogic.listYieldsToDetail(
            splitWidth: splitWidth,
            minimumColumnWidth: minimumColumnWidth,
            isRegularWidth: isRegularWidth,
            detailIsEmpty: detailIsEmpty)
    }

    /// El detalle enseña su vacío («Elige un…»): sin nada abierto, esconder la lista deja la pantalla sin salida.
    @ObservationIgnored fileprivate var detailIsEmpty = false

    fileprivate func emptyDetailAppeared() {
        detailIsEmpty = true
        shownDetailID = nil
        keepListWhileDetailIsEmpty()
    }

    fileprivate func emptyDetailDisappeared() {
        detailIsEmpty = false
    }

    /// En una ventana donde la lista va superpuesta (iPad mini en vertical) el split arranca con ella retirada
    /// (medido). Con el detalle vacío eso deja solo «Elige un…»: la lista vuelve.
    fileprivate func keepListWhileDetailIsEmpty() {
        if detailIsEmpty, columnVisibility == .detailOnly { columnVisibility = .all }
    }

    /// Algo se acaba de abrir en el detalle: si la lista lo estaba tapando, o no le deja sitio legible, se retira.
    func didShowDetail() {
        detailIsEmpty = false
        let covers = ListDetailOverlayLogic.listCoversDetail(
            splitWidth: splitWidth,
            detailWidth: detailWidth,
            listIsShown: columnVisibility != .detailOnly)
        if covers || listYields { columnVisibility = .detailOnly }
    }
}

/// Cuánto del detalle tapa la lista cuando flota encima. Lógica pura para poder fijarla con tests.
enum ListDetailEmptyInsetLogic {
    /// La lista flota encima (el detalle mide el split entero con la lista a la vista): tapa su propio ancho, sin
    /// pasar del detalle. Lado a lado o con la lista retirada, nada.
    static func coveredLeadingWidth(
        splitWidth: CGFloat, detailWidth: CGFloat, listWidth: CGFloat, listIsShown: Bool
    ) -> CGFloat {
        guard listWidth > 0,
              ListDetailOverlayLogic.listCoversDetail(
                  splitWidth: splitWidth, detailWidth: detailWidth, listIsShown: listIsShown)
        else { return 0 }
        return min(listWidth, detailWidth)
    }
}

extension EnvironmentValues {
    /// El split que contiene esta vista. Fuera de un `ListDetailSplit` es `nil`.
    @Entry var listDetailSplit: ListDetailSplitState? = nil
}

extension View {
    /// Marca el vacío de la columna de detalle («Elige un registro…»): mientras se vea, la lista no se esconde.
    func marksEmptyDetailColumn() -> some View {
        modifier(MarksEmptyDetailColumn())
    }

    /// Para la página que monta un `ListDetailSplit`, desde FUERA (quien la monta): en una ventana ancha donde no caben
    /// dos columnas legibles (iPhone Duo abierto en vertical, iPad mini en vertical; con texto de accesibilidad, también
    /// el Pro Max girado y el iPad mini en horizontal), la página entera ve compacto y se comporta como en un iPhone —
    /// lista sola, lo abierto empujado o en hoja. Va fuera porque la página lee el size class por su cuenta para
    /// decidir hoja o columna (`RecordsStandaloneView`, `GroupsContainerView`).
    func foldsListDetailWhenColumnsDontFit() -> some View {
        modifier(FoldsListDetailWhenColumnsDontFit())
    }

    /// Marca una vista como «lo abierto» de la columna de detalle: al aparecer, si la lista la estaba tapando, el
    /// split la retira. En iPhone (split plegado) no hay lista encima y no pasa nada. Con `id`, la fila de la lista que
    /// lleve `marksOpenInDetailColumn(id:)` con ese mismo valor se marca mientras esté abierta.
    func announcesShownInDetailColumn(id: AnyHashable? = nil) -> some View {
        modifier(AnnouncesShownInDetailColumn(id: id))
    }

    /// La fila de la lista cuyo detalle está abierto al lado: el contorno de acento de las tarjetas elegidas
    /// (`selectableCard`) y el rasgo «seleccionado» para VoiceOver. Solo con lista y detalle a la vez; en iPhone y
    /// fuera de un `ListDetailSplit`, nada.
    func marksOpenInDetailColumn(id: AnyHashable, cornerRadius: CGFloat) -> some View {
        modifier(MarksOpenInDetailColumn(id: id, cornerRadius: cornerRadius))
    }
}

private struct AnnouncesShownInDetailColumn: ViewModifier {
    @Environment(\.listDetailSplit) private var split
    let id: AnyHashable?

    func body(content: Content) -> some View {
        content
            .onAppear {
                split?.didShowDetail()
                split?.showDetail(id: id)
            }
            .onDisappear { split?.hideDetail(id: id) }
    }
}

private struct MarksOpenInDetailColumn: ViewModifier {
    @Environment(\.listDetailSplit) private var split
    @Environment(\.yalaTheme) private var theme
    let id: AnyHashable
    let cornerRadius: CGFloat

    private var isOpen: Bool {
        guard let split, split.marksOpenRow else { return false }
        return split.shownDetailID == id
    }

    func body(content: Content) -> some View {
        let open = isOpen
        content
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(theme.accent, lineWidth: 2)
                    .opacity(open ? 1 : 0)
                    .allowsHitTesting(false)
            }
            .accessibilityAddTraits(open ? .isSelected : [])
    }
}

private struct FoldsListDetailWhenColumnsDontFit: ViewModifier {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var pageWidth: CGFloat = 0

    private var folds: Bool {
        ListDetailOverlayLogic.foldsToSingleColumn(
            pageWidth: pageWidth,
            minimumColumnWidth: DS.Adaptive.listColumnWidths(isAccessibilityText: dynamicTypeSize.isAccessibilitySize).min,
            isRegularWidth: horizontalSizeClass == .regular)
    }

    func body(content: Content) -> some View {
        content
            .environment(\.horizontalSizeClass, folds ? .compact : horizontalSizeClass)
            // El ancho tal cual: ya viene sin la isla ni la barra lateral, aunque el proxy siga reportando esos
            // márgenes (Pro Max girado: 832 con 62 + 62; restarlos los contaba dos veces).
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { pageWidth = $0 }
    }
}

private struct MarksEmptyDetailColumn: ViewModifier {
    @Environment(\.listDetailSplit) private var split

    func body(content: Content) -> some View {
        content
            // Con la lista flotando encima (Yala IA al lado), el vacío se centra en lo que queda a la vista. Un valor,
            // no un `if`: cambiar la estructura rehace la vista.
            .safeAreaPadding(.leading, split?.coveredLeadingWidth ?? 0)
            .onAppear { split?.emptyDetailAppeared() }
            .onDisappear { split?.emptyDetailDisappeared() }
    }
}

struct ListDetailSplit<ListColumn: View, DetailColumn: View>: View {
    private let preferredCompactColumn: Binding<NavigationSplitViewColumn>?
    private let list: ListColumn
    private let detail: DetailColumn

    @State private var state = ListDetailSplitState()
    /// Size class de la VENTANA: se lee aquí, fuera del `NavigationSplitView` (dentro, la lista es compacta).
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    /// Con texto de accesibilidad la columna de lista se ensancha: es el tamaño del contenido, no el aparato.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// El pliegue del iPhone Duo abierto en horizontal, en el espacio del split (ver `readsVerticalFold(_:)`).
    @State private var fold: ClosedRange<CGFloat>?

    private var columnWidths: DS.Adaptive.ListColumnWidths {
        DS.Adaptive.listColumnWidths(isAccessibilityText: dynamicTypeSize.isAccessibilitySize)
    }

    /// `preferredCompactColumn`: qué columna se ve con el split plegado. `nil` deja la del sistema (la lista, y lo
    /// empujado encima).
    init(
        preferredCompactColumn: Binding<NavigationSplitViewColumn>? = nil,
        @ViewBuilder list: () -> ListColumn,
        @ViewBuilder detail: () -> DetailColumn
    ) {
        self.preferredCompactColumn = preferredCompactColumn
        self.list = list()
        self.detail = detail()
    }

    var body: some View {
        split
            .navigationSplitViewStyle(.balanced)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { state.splitWidthChanged(to: $0) }
            .onChange(of: state.columnVisibility) { _, _ in state.columnVisibilityChanged() }
            .onChange(of: horizontalSizeClass, initial: true) { _, newClass in
                state.isRegularWidth = newClass == .regular
            }
            .onChange(of: columnWidths.min, initial: true) { _, newMin in state.minimumColumnWidth = newMin }
            .readsVerticalFold($fold)
            .environment(\.listDetailSplit, state)
    }

    @ViewBuilder
    private var split: some View {
        if let preferredCompactColumn {
            NavigationSplitView(columnVisibility: $state.columnVisibility, preferredCompactColumn: preferredCompactColumn) {
                listColumn
            } detail: {
                detailColumn
            }
        } else {
            NavigationSplitView(columnVisibility: $state.columnVisibility) {
                listColumn
            } detail: {
                detailColumn
            }
        }
    }

    /// El ancho va DETRÁS de todo lo demás de la columna: con un `.toolbar(removing:)` detrás, el split lo ignora
    /// sin avisar (medido).
    private var listColumn: some View {
        let widths = columnWidths
        let ideal = DS.Adaptive.listColumnIdealWidth(widths, fold: fold)
        return list
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { state.listWidthChanged(to: $0) }
            .navigationSplitViewColumnWidth(min: widths.min, ideal: ideal, max: widths.max)
    }

    private var detailColumn: some View {
        detail
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { state.detailWidthChanged(to: $0) }
    }

}

