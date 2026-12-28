//
//  MoreView.swift
//  Yala
//
//  Dashboard de navegación de la tab "Más": TODAS las páginas de la app (las del
//  tab bar + las ocultas) y sus sub-tabs. Desde la opción B (2.4, decisión de
//  Jürgen del 11-dic-2026): dos accesos grandes arriba (Panel y Registros, o los
//  que se elijan en Personalizar) y, debajo, cada sección como un bloque de filas
//  de solo título. Qué va en cada sitio lo decide `VistaMasArmado`. En la shell de
//  «Solo grupos» solo muestra el CTA "Activar Yala completo".
//

import SwiftUI

/// Secciones reordenables del dashboard "Más". Los dos accesos de arriba van aparte (`VistaMasArmado.arriba`).
enum MoreSectionKind: String, CaseIterable, Identifiable {
    case statistics
    case planning
    case reports
    case tools

    var id: String { rawValue }

    var title: String {
        switch self {
        case .statistics: return L10n.Tab.statistics
        case .planning: return L10n.Tab.planning
        case .reports: return L10n.Tab.reports
        case .tools: return L10n.More.toolsSection
        }
    }

    var icon: String {
        switch self {
        case .statistics: return ConfigurableTab.statistics.iconName
        case .planning: return ConfigurableTab.planning.iconName
        case .reports: return ConfigurableTab.reports.iconName
        case .tools: return "wrench.and.screwdriver"
        }
    }

    /// Resuelve el orden custom guardado, añadiendo al final las secciones que falten.
    static func ordered(from stored: [String]) -> [MoreSectionKind] {
        let resolved = stored.compactMap { MoreSectionKind(rawValue: $0) }
        let missing = allCases.filter { !resolved.contains($0) }
        return resolved + missing
    }
}

struct MoreView: View {
    @Environment(\.yalaTheme) private var theme
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(SessionState.self) private var sessionState
    @Environment(SceneNavigation.self) private var navigation
    /// La página que se ve: abrir Más apaga su punto de «algo nuevo» (Y23-10). Las páginas se montan al arrancar.
    @Environment(\.isRootPageShown) private var isRootPageShown
    @State private var showProfile = false
    @State private var showEditor = false
    /// La posición del scroll: la mueve una guía de lugar para traer a la vista lo que enmarca.
    @State private var scrollPosition = ScrollPosition(edge: .top)

    /// GC-08: sin sesión privada en este teléfono solo Grupos es accesible; el dashboard personal se
    /// oculta y se muestra el CTA «Activar Yala completo». Reactivo por el espejo observable del eje.
    private var isGroupsFocusedShell: Bool {
        sessionState.isGroupsFocusedShell
    }

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Qué va arriba y qué filas lleva cada sección (sin huecos; respeta el orden guardado y «Solo gastos»).
    private var armado: VistaMasArmado {
        VistaMasArmado.armar(
            ordenSecciones: appPreferences.moreSectionOrder,
            arribaGuardado: appPreferences.moreTopAccesses,
            soloGastos: sessionState.isExpensesOnlyMode
        )
    }

    /// Las secciones que salen, en el orden de la persona. Una sección sin filas no está.
    private var orderedSectionKinds: [MoreSectionKind] {
        armado.secciones.map(\.kind)
    }

    /// Mismo criterio que `ProfileView.effectiveColorfulIcons`: el toggle de
    /// Ajustes manda salvo que el tema fuerce monocromo (solo Minimalista).
    private var effectiveColorfulIcons: Bool {
        theme.forcesMonochromeIcons ? false : appPreferences.colorfulIcons
    }

    /// Color del badge de icono: el color propio del item si "Iconos coloridos"
    /// está activo, o `.primary` si está apagado (o el tema fuerza monocromo).
    private func iconColor(_ colorful: Color) -> Color {
        effectiveColorfulIcons ? colorful : .primary
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: DS.Spacing.xl) {
                        if isGroupsFocusedShell {
                            activateFullYalaButton
                        } else {
                            dashboardContent
                        }
                    }
                    .padding(.horizontal, DS.Spacing.lg)
                    .padding(.vertical, DS.Spacing.xxl)
                    .scrollTargetLayout()
            }
            .scrollPosition($scrollPosition)
            // Una guía de lugar que enmarca tarjetas de Más las trae a la vista antes: con Más desplazado, lo que debía
            // enmarcar quedaba fuera y la guía no señalaba nada (observación del iPhone 14, 25-nov-2026, paso 6).
            .task(id: GuideRevealKey(targetIDs: guideTargetIDs, isShown: isRootPageShown)) {
                await revealGuideTarget()
            }
            .navigationTitle(L10n.Tab.more)
            .navigationBarTitleDisplayMode(.inline)
            .yalaScreenBackground(.panel)
            .prefersToolbarItemsInVerticalBar()
            .toolbar {
                if !isGroupsFocusedShell {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            showEditor = true
                        } label: {
                            Image(systemName: "slider.horizontal.3")
                        }
                        .accessibilityLabel(L10n.More.Editor.title)
                        .accessibilityIdentifier("more_editor_button")
                    }
                }
                // Mismo control de perfil que el Panel: el perfil queda a mano desde Más
                // sin tener que buscar su tarjeta en Herramientas.
                ProfileToolbarItem {
                    showProfile = true
                }
            }
        }
        // Sin `.transaction { $0.animation = nil }` (card C5, 2026-11-02): lo puso `c6d44bac8` (2026-01-15) contra un
        // parpadeo al abrir Ajustes desde la vista Más de entonces, y su propio mensaje dice que no lo arregló; ese mismo
        // día el apagado de `ContentView` sobre la `TabView` cubrió el parpadeo. Lo único que hacía era apagar las
        // animaciones de Ajustes solo cuando se abría desde aquí. Desde el Panel y Grupos nunca lo llevó.
        // La parte de las guías «dónde vive cada cosa» que vive aquí (Y23-15): foco en las tarjetas y «Entendido».
        .placeGuideMoreHost()
        .onChange(of: isRootPageShown, initial: true) { _, shown in
            if shown { MoreTabNews.shared.clear() }
        }
        .sheet(isPresented: $showProfile) {
            ProfileView()
        }
        .sheet(isPresented: $showEditor, onDismiss: { navigation.isEditingTabBarLayout = false }) {
            MoreEditorSheet()
                // La barra de pestañas espera a que se cierre el editor para montar lo elegido (card fozu).
                .onAppear { navigation.isEditingTabBarLayout = true }
                .onDisappear { navigation.isEditingTabBarLayout = false }
        }
    }

    // MARK: - Guías de lugar

    /// Las tarjetas que enmarca la guía en curso, si enmarca alguna de Más.
    private var guideTargetIDs: [String]? {
        guard case .moreItems(let ids) = PlaceGuideCenter.shared.stage?.target else { return nil }
        return ids
    }

    private struct GuideRevealKey: Equatable {
        let targetIDs: [String]?
        let isShown: Bool
    }

    /// Lleva arriba la sección donde están las tarjetas señaladas, con Más ya a la vista: la guía arranca justo antes de
    /// abrir la pestaña, y desplazar la página oculta no la movía (medido en XCUITest el 2026-11-25). Dos veces: la
    /// segunda, cuando la pestaña terminó de aparecer.
    private func revealGuideTarget() async {
        guard isRootPageShown, let ids = guideTargetIDs, !isGroupsFocusedShell else { return }
        let sections = orderedSectionKinds.map { kind in (kind, accesos(for: kind).map(\.rawValue)) }
        guard let kind = MorePlaceGuideScroll.section(containing: ids, in: sections) else { return }
        for delay in MorePlaceGuideScroll.revealDelays {
            do { try await Task.sleep(for: delay) } catch { return }
            scrollPosition.scrollTo(id: MorePlaceGuideScroll.sectionID(kind), anchor: .top)
        }
    }

    // MARK: - Dashboard

    @ViewBuilder
    private var dashboardContent: some View {
        // Arriba, los dos accesos grandes (por defecto Panel y Registros, opción B). Con texto de accesibilidad, uno por
        // fila: lado a lado no caben sin cortar el título.
        let arriba = armado.arriba
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: DS.Spacing.md) {
                    ForEach(arriba) { topCard($0) }
                }
            } else {
                HStack(alignment: .top, spacing: DS.Spacing.md) {
                    ForEach(arriba) { topCard($0) }
                }
                // Las dos tarjetas miden lo que la más alta (frase de una o dos líneas).
                .fixedSize(horizontal: false, vertical: true)
            }
        }

        ForEach(orderedSectionKinds) { kind in
            MoreSectionBlock(
                kind: kind,
                accesos: accesos(for: kind),
                tint: { iconColor($0.colorfulTint) },
                action: open
            )
        }
    }

    /// Una de las dos tarjetas grandes de arriba: ícono, título y su frase corta.
    private func topCard(_ acceso: MoreAccess) -> some View {
        MoreNavCard(
            icon: acceso.icon,
            title: acceso.title,
            subtitle: acceso.subtitle,
            identifier: acceso.cardIdentifier,
            iconColor: iconColor(acceso.colorfulTint),
            action: { open(acceso) }
        )
        // Un acceso subido arriba sigue siendo destino de su guía «dónde vive cada cosa» (Y23-15).
        .placeGuideAnchor(acceso.rawValue)
    }

    /// Las filas de una sección (sin los que están arriba).
    private func accesos(for kind: MoreSectionKind) -> [MoreAccess] {
        armado.secciones.first { $0.kind == kind }?.accesos ?? []
    }

    /// Adónde lleva cada acceso: los mismos destinos que las tarjetas de antes de la opción B.
    private func open(_ acceso: MoreAccess) {
        switch acceso {
        case .panel: RouterEntryGate.shared.submit(.navigate(.panel))
        case .records: RouterEntryGate.shared.submit(.navigate(.recordsStandalone))
        case .insights: navigation.navigateToDetail(.insights)
        case .trends: navigation.navigateToDetail(.trends)
        case .categories: navigation.navigateToDetail(.categories)
        case .budgets: navigation.navigateToBudgets(byPayCycle: nil)
        case .scheduledPayments: navigation.navigateToScheduledPayments()
        case .installments: navigation.navigateToInstallments()
        case .goals: navigation.navigateToGoals()
        case .comparativa: navigation.navigateToReport(.comparativa)
        case .flujoDeCaja: navigation.navigateToReport(.flujoDeCaja)
        case .groups: RouterEntryGate.shared.submit(.navigate(.groups))
        case .profile: showProfile = true
        }
    }

    // MARK: - Activate Full Yala (GC-08)

    /// Card p0iu: quien eligió «Solo grupos» sobre Yala completo ve «Volver a Yala completo»; el mismo intent lleva a la
    /// vuelta (`ContentView`), no a la activación.
    private var returnEntry: UsageModeLogic.ReturnEntry {
        UsageModeLogic.returnEntry(hasPrivateSession: sessionState.hasPrivateSession)
    }

    private var activateFullYalaButton: some View {
        Button {
            RouterEntryGate.shared.submit(.presentFullModeActivation)
        } label: {
            HStack(spacing: DS.FormRow.iconSpacing) {
                Image(systemName: "sparkles")
                    .font(DS.Typography.label)
                    .foregroundStyle(.thOnAccent)
                    .frame(width: DS.FormRow.iconWidth, height: DS.FormRow.iconWidth)
                    .background(
                        RoundedRectangle(cornerRadius: 6)
                            .fill(theme.accent)
                    )

                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(returnEntry == .comeBack ? L10n.UsageMode.backTitle : L10n.Groups.Activate.title)
                        .font(DS.Typography.body)
                        .foregroundStyle(.primary)

                    Text(returnEntry == .comeBack ? L10n.UsageMode.backSubtitle : L10n.Groups.Activate.subtitle)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(DS.Typography.chevron)
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, DS.FormRow.paddingH)
            .padding(.vertical, DS.FormRow.paddingV)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .solidCard(radius: DS.Radius.xl)
        .dsSubtleShadow()
    }
}

/// Dónde desplazar Más para que se vea lo que señala una guía de lugar.
enum MorePlaceGuideScroll {
    /// Las esperas antes de cada desplazamiento: enseguida y cuando la pestaña ya apareció.
    static let revealDelays: [Duration] = [.zero, .milliseconds(250)]

    /// La identidad que el `ForEach` de las secciones ya da a cada una. Un `.id` propio dentro del `ForEach` no servía de
    /// ancla: el desplazamiento por id no lo encontraba (medido en el simulador el 2026-11-25).
    static func sectionID(_ kind: MoreSectionKind) -> String { kind.id }

    /// La primera sección (en el orden de la persona) que contiene alguna de las tarjetas señaladas.
    static func section(containing ids: [String], in sections: [(MoreSectionKind, [String])]) -> MoreSectionKind? {
        sections.first { _, itemIDs in itemIDs.contains(where: ids.contains) }?.0
    }
}
