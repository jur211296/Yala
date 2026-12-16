//
//  CoachMarkOverlay.swift
//  Yala
//
//  Custom coach mark overlay with spotlight dimming and guided navigation.
//  Replaces TipKit popoverTip for guided tours (Groups A and B).
//

import SwiftUI

// MARK: - CoachMarkStep

struct CoachMarkStep: Identifiable {
    let id: String
    let title: String
    let message: String
    let spotlightPadding: CGFloat
    /// El paso avanza al HACER lo que señala (Y23-08, guía del formulario): el foco deja pasar el toque a lo de debajo y
    /// la tarjeta no lleva «Siguiente» salvo que `primaryLabel` lo pida. Quien monta la guía avanza `currentIndex`
    /// cuando la acción ocurre. Los tours de siempre lo dejan en `false`.
    let advancesByAction: Bool
    /// El texto del botón principal. `nil` = «Siguiente» / «Listo», como siempre (o ninguno si `advancesByAction`).
    let primaryLabel: String?
    /// Un segundo botón con nombre propio («Escribir»). Lo atiende el `onSecondary` de la guía.
    let secondaryLabel: String?

    init(
        id: String, title: String, message: String, spotlightPadding: CGFloat = DS.Spacing.sm,
        advancesByAction: Bool = false, primaryLabel: String? = nil, secondaryLabel: String? = nil
    ) {
        self.id = id
        self.title = title
        self.message = message
        self.spotlightPadding = spotlightPadding
        self.advancesByAction = advancesByAction
        self.primaryLabel = primaryLabel
        self.secondaryLabel = secondaryLabel
    }

    /// Si la tarjeta lleva botón principal.
    var showsPrimaryButton: Bool { !advancesByAction || primaryLabel != nil }
}

// MARK: - Anchor Preference Key

struct CoachMarkAnchorKey: PreferenceKey {
    static var defaultValue: [String: Anchor<CGRect>] = [:]
    static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

// MARK: - Anchor Modifier

extension View {
    /// Registers this view as a coach mark anchor with the given ID.
    /// Sets `.id()` for ScrollViewReader and uses `transformAnchorPreference`
    /// so multiple anchors on the same view don't overwrite each other.
    func coachMarkAnchor(_ id: String) -> some View {
        self
            .id(id)
            .transformAnchorPreference(key: CoachMarkAnchorKey.self, value: .bounds) { dict, anchor in
                dict[id] = anchor
            }
    }
}

// MARK: - Animatable Spotlight Rect

/// Wrapper around CGRect that conforms to Animatable without polluting the global CGRect type.
private struct AnimatableRect: Animatable {
    var x, y, width, height: CGFloat

    init(_ rect: CGRect) {
        self.x = rect.origin.x
        self.y = rect.origin.y
        self.width = rect.size.width
        self.height = rect.size.height
    }

    var rect: CGRect { CGRect(x: x, y: y, width: width, height: height) }

    var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<CGFloat, CGFloat>> {
        get { .init(.init(x, y), .init(width, height)) }
        set {
            x = newValue.first.first
            y = newValue.first.second
            width = newValue.second.first
            height = newValue.second.second
        }
    }
}

// MARK: - Animatable Spotlight Shape

/// A shape that fills everything EXCEPT a rounded rect hole (the spotlight).
/// Because it's a Shape, SwiftUI can animate changes to the hole's position and size.
private struct SpotlightCutoutShape: Shape {
    var spotlight: AnimatableRect
    var cornerRadius: CGFloat

    var animatableData: AnimatablePair<AnimatableRect.AnimatableData, CGFloat> {
        get { .init(spotlight.animatableData, cornerRadius) }
        set {
            spotlight.animatableData = newValue.first
            cornerRadius = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addRect(rect)
        path.addRoundedRect(
            in: spotlight.rect,
            cornerSize: CGSize(width: cornerRadius, height: cornerRadius)
        )
        return path
    }
}

// MARK: - Animatable Spotlight Border

/// Draws just the rounded rect border of the spotlight, sharing the same
/// AnimatableRect mechanism so the glow stays in sync with the cutout.
private struct SpotlightBorderShape: Shape {
    var spotlight: AnimatableRect
    var cornerRadius: CGFloat

    var animatableData: AnimatablePair<AnimatableRect.AnimatableData, CGFloat> {
        get { .init(spotlight.animatableData, cornerRadius) }
        set {
            spotlight.animatableData = newValue.first
            cornerRadius = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        Path(roundedRect: spotlight.rect, cornerRadius: cornerRadius)
    }
}

// MARK: - Layout Constants

private enum CoachMarkLayout {
    static let dimOpacity: Double = 0.65
    static let darkDimOpacity: Double = 0.75
    static let tooltipGap: CGFloat = 80
    /// Lo mínimo entre la tarjeta y el borde del área segura.
    static let screenMargin: CGFloat = DS.Spacing.md
    static let visibilityMargin: CGFloat = 100
    static let spotlightBorderWidth: CGFloat = 2.5
}

/// Dónde va el centro de la tarjeta de la guía.
enum CoachMarkTooltipLogic {
    /// Los tours de siempre, a la distancia fija de siempre. Un paso de acción (la guía del formulario, Y23-08), o
    /// cualquiera con el texto más grande que el de fábrica, deja la tarjeta entera junto al foco, con su alto medido: más
    /// alta, a la distancia fija tapaba lo que señala. Y siempre entre las barras: la tarjeta no puede dejar «Omitir guía»
    /// ni «Siguiente» fuera de alcance (YAL-83). Si no cabe ni así, centrada entre ellas.
    static func centerY(target: CGRect, isAbove: Bool, tooltipHeight: CGFloat, safeTop: CGFloat, safeBottom: CGFloat,
                        hugsTarget: Bool, fixedGap: CGFloat, hugGap: CGFloat, screenMargin: CGFloat) -> CGFloat {
        let fixed = isAbove ? target.minY - fixedGap : target.maxY + fixedGap
        guard tooltipHeight > 0 else { return fixed }
        let hugged = isAbove ? target.minY - hugGap - tooltipHeight / 2 : target.maxY + hugGap + tooltipHeight / 2
        let lowest = safeTop + screenMargin + tooltipHeight / 2
        let highest = safeBottom - screenMargin - tooltipHeight / 2
        guard lowest <= highest else { return (safeTop + safeBottom) / 2 }
        return min(max(hugsTarget ? hugged : fixed, lowest), highest)
    }
}

// MARK: - Coach Mark Overlay

struct CoachMarkOverlay: View {
    let steps: [CoachMarkStep]
    let anchors: [String: Anchor<CGRect>]
    let proxy: GeometryProxy
    /// Lo que tapan las barras: la tarjeta se queda entre ellas.
    let safeArea: EdgeInsets
    let scrollProxy: ScrollViewProxy?
    @Binding var currentIndex: Int
    @Binding var isPresented: Bool
    /// Lo que hace «Omitir guía». `nil` = lo mismo que terminarla (`onComplete`), que es lo justo cuando la guía es
    /// una sola pantalla. Una guía de varias fases (el tour Pro) pasa aquí cómo darla por vista ENTERA.
    let onSkip: (() -> Void)?
    let onComplete: () -> Void
    /// El segundo botón de un paso (`CoachMarkStep.secondaryLabel`), con el id del paso.
    var onSecondary: ((String) -> Void)? = nil

    @Environment(\.yalaTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var isVisible = false
    @State private var showTooltip = false
    /// Prevents interaction during transitions and initial appearance
    @State private var isTransitioning = false
    /// El alto de la tarjeta, para dejarla junto al foco sin taparlo en los pasos de acción (Y23-08).
    @State private var tooltipHeight: CGFloat = 0
    /// Bumped after programmatic scroll to force re-evaluation of anchor frames
    @State private var scrollSettleToken = 0
    /// Incremented on each transition; stale asyncAfter closures bail out when their
    /// captured generation no longer matches.
    @State private var transitionGeneration: UInt = 0

    private var currentStep: CoachMarkStep? {
        guard currentIndex < steps.count else { return nil }
        return steps[currentIndex]
    }

    /// Resolves the current anchor frame, returning nil if off-screen
    private func resolveFrame(for step: CoachMarkStep) -> CGRect? {
        guard let anchor = anchors[step.id] else { return nil }
        let frame = proxy[anchor]
        let visibleBounds = CGRect(origin: .zero, size: proxy.size)
        let expandedBounds = visibleBounds.insetBy(dx: 0, dy: -CoachMarkLayout.visibilityMargin)
        guard expandedBounds.intersects(frame) else { return nil }
        return frame
    }

    /// Padded spotlight rect for the given step and frame
    private func spotlightRect(for step: CoachMarkStep, frame: CGRect) -> CGRect {
        let padding = step.spotlightPadding
        return CGRect(
            x: frame.minX - padding,
            y: frame.minY - padding,
            width: frame.width + padding * 2,
            height: frame.height + padding * 2
        )
    }

    var body: some View {
        // scrollSettleToken dependency forces re-evaluation after programmatic scroll
        let _ = scrollSettleToken
        ZStack {
            if let step = currentStep, let frame = resolveFrame(for: step) {
                let rect = spotlightRect(for: step, frame: frame)
                let cornerRadius = min(DS.Radius.lg, rect.height / 2)

                let isDarkTheme = theme.baseColorScheme == .dark
                let dimOpacity = isDarkTheme ? CoachMarkLayout.darkDimOpacity : CoachMarkLayout.dimOpacity

                // Dimmed background with animated spotlight cutout
                let cutout = SpotlightCutoutShape(spotlight: AnimatableRect(rect), cornerRadius: cornerRadius)
                cutout
                    .fill(.black.opacity(dimOpacity), style: FillStyle(eoFill: true))
                    .ignoresSafeArea()
                    .opacity(isVisible ? 1 : 0)
                    .allowsHitTesting(true)
                    // Un paso que avanza al hacer la acción deja el foco libre: el toque llega a lo que señala
                    // (Y23-08). Los demás tapan la pantalla entera, como siempre.
                    .contentShape(step.advancesByAction ? AnyShape(cutout) : AnyShape(Rectangle()), eoFill: true)
                    // Tocar la zona oscura cierra la guía, como «Omitir guía» (UX 2.2 · L5-9): antes avanzaba al
                    // paso siguiente, y en iOS tocar fuera cierra. En un paso de acción no cierra: el dedo que
                    // falla el foco por poco tiraría la guía entera.
                    .onTapGesture {
                        guard !isTransitioning, !step.advancesByAction else { return }
                        dismissAndComplete(skipped: true)
                    }

                // Borde sólido del color de la app alrededor del foco, sin brillo (UX 2.2 · L5-10, variante 1).
                // Antes era un borde difuso con sombra de color, y solo en temas oscuros.
                SpotlightBorderShape(spotlight: AnimatableRect(rect), cornerRadius: cornerRadius)
                    .stroke(theme.accent, lineWidth: CoachMarkLayout.spotlightBorderWidth)
                    .ignoresSafeArea()
                    .opacity(isVisible ? 1 : 0)
                    .allowsHitTesting(false)

                // Tooltip card
                tooltipCard(step: step, targetFrame: frame)
                    .opacity(showTooltip ? 1 : 0)
                    .offset(y: showTooltip ? 0 : 8)
            } else if isTransitioning {
                // Full-screen tap blocker while scrolling to a target that is not yet visible.
                // Prevents touch leakage to underlying content during programmatic scroll.
                Color.black.opacity(0.001)
                    .ignoresSafeArea()
                    .allowsHitTesting(true)
                    .contentShape(Rectangle())
                    .onTapGesture { }
            }
        }
        // Card v84b: el Panel monta la guía dentro de su pestaña, donde `ContentView` apaga las transacciones y un
        // `withAnimation` no anima nada: el oscurecido, el foco y la tarjeta salían en seco. Implícitas aquí, en el
        // contenedor común, animan igual dentro de una pestaña y en una hoja (Ajustes).
        .animation(reduceMotion ? nil : DS.Animation.appear, value: isVisible)
        .animation(reduceMotion ? nil : DS.Animation.appear, value: showTooltip)
        .animation(reduceMotion ? nil : DS.Animation.selection, value: currentIndex)
        .onAppear {
            handleStepTransition(initial: true)
        }
        .onChange(of: currentIndex) { _, _ in
            handleStepTransition(initial: false)
        }
        // Red: si el overlay se desmonta con una transición en vuelo, ningún
        // Task pendiente debe poder dejar el tap-blocker armado al remontar.
        .onDisappear {
            transitionGeneration += 1
            isTransitioning = false
        }
    }

    // MARK: - Step Transitions

    private func handleStepTransition(initial: Bool) {
        guard let step = currentStep else {
            // Fin del tour (currentIndex fuera de steps) con una transición en
            // vuelo: sin este reset, `isTransitioning` quedaba pegado y la rama
            // del tap-blocker invisible (opacity 0.001, hit-testeable) seguía
            // montada tragándose TODOS los taps — la misma clase de trampa que
            // el bug "toolbar muerta" del InboxAlertModal (TestFlight 2.0.5).
            transitionGeneration += 1
            isTransitioning = false
            return
        }
        isTransitioning = true
        transitionGeneration += 1
        let gen = transitionGeneration

        // Scroll to center the target on every step transition for best visibility.
        // scrollTo is a no-op for elements already centered or outside ScrollView (toolbar items).
        let shouldScroll = scrollProxy != nil
        let isOffScreen = resolveFrame(for: step) == nil

        if shouldScroll && (isOffScreen || !initial) {
            // Target off-screen or advancing between steps — scroll then show
            scrollThenShow(step: step, initial: initial, gen: gen)
        } else if shouldScroll && initial {
            // First appearance, target already visible — scroll to center then show
            withAnimation(reduceMotion ? nil : .easeInOut(duration: DS.Animation.normal)) {
                scrollProxy?.scrollTo(step.id, anchor: .center)
            }
            Task {
                try? await Task.sleep(for: .seconds(DS.Animation.normal + 0.1))
                guard transitionGeneration == gen else { return }
                scrollSettleToken += 1
                isVisible = true
                try? await Task.sleep(for: .seconds(DS.Animation.fast))
                guard transitionGeneration == gen else { return }
                isTransitioning = false
                showTooltip = true
            }
        } else if initial {
            // No scroll proxy — fade in directly
            Task {
                try? await Task.sleep(for: .milliseconds(50))
                guard transitionGeneration == gen else { return }
                isVisible = true
                try? await Task.sleep(for: .seconds(DS.Animation.fast))
                guard transitionGeneration == gen else { return }
                isTransitioning = false
                showTooltip = true
            }
        } else {
            // Target visible, no scroll — crossfade tooltip
            showTooltip = false
            Task {
                try? await Task.sleep(for: .seconds(DS.Animation.fast))
                guard transitionGeneration == gen else { return }
                isTransitioning = false
                // El paso puede cambiar en el mismo instante en que la guía vuelve a montarse (Y23-08: se esconde con
                // una hoja encima y, al cerrarse, avanza): la entrada que encendía el oscurecido ya no corre.
                isVisible = true
                showTooltip = true
            }
        }
    }

    private func scrollThenShow(step: CoachMarkStep, initial: Bool, gen: UInt) {
        // Hide tooltip during scroll (spotlight stays dimmed)
        if !initial {
            showTooltip = false
        }

        // Scroll to the target
        withAnimation(reduceMotion ? nil : .easeInOut(duration: DS.Animation.normal)) {
            scrollProxy?.scrollTo(step.id, anchor: .center)
        }

        // Wait for scroll to settle, then show
        Task {
            try? await Task.sleep(for: .seconds(DS.Animation.normal + 0.15))
            guard transitionGeneration == gen else { return }
            scrollSettleToken += 1
            isTransitioning = false
            if !isVisible {
                isVisible = true
            }
            try? await Task.sleep(for: .seconds(DS.Animation.fast))
            guard transitionGeneration == gen else { return }
            showTooltip = true
        }
    }

    // MARK: - Tooltip Card

    private func tooltipCard(step: CoachMarkStep, targetFrame: CGRect) -> some View {
        let screenHeight = proxy.size.height
        let isAbove = targetFrame.midY > screenHeight * 0.4

        return VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            // El avance en una píldora rellena, arriba (UX 2.2 · L5-10): «1/9» abajo casi no se veía.
            if steps.count > 1 {
                Text(L10n.TipKit.stepProgress(currentIndex + 1, steps.count))
                    .font(DS.Typography.labelSmall.bold())
                    .foregroundStyle(.thOnAccent)
                    .padding(.horizontal, DS.Spacing.sm)
                    .padding(.vertical, DS.Spacing.xxs)
                    .background(Capsule().fill(theme.accent))
                    .accessibilityIdentifier("coach_mark_progress")
            }

            // Con el texto al máximo en un iPhone pequeño la tarjeta no cabe en la pantalla: se desplaza su texto y los
            // botones quedan a la vista (YAL-83).
            ViewThatFits(in: .vertical) {
                tooltipText(step)
                ScrollView { tooltipText(step) }
            }

            // Navigation buttons. En un paso de acción con dos botones y texto grande no caben en una fila: debajo uno de
            // otro (ficha de Primeros pasos: el texto grande no corta). Los tours de siempre, en su fila de siempre.
            Group {
                if step.advancesByAction || dynamicTypeSize.isAccessibilitySize {
                    ViewThatFits(in: .horizontal) {
                        HStack { skipButton; Spacer(); actionButtons(step) }
                        VStack(alignment: .leading, spacing: DS.Spacing.sm) { actionButtons(step); skipButton }
                    }
                } else {
                    HStack { skipButton; Spacer(); actionButtons(step) }
                }
            }
            .padding(.top, DS.Spacing.xs)
        }
        .padding(DS.Spacing.xl)
        .background {
            if theme.usesMaterial {
                RoundedRectangle(cornerRadius: DS.Radius.lg)
                    .fill(.ultraThinMaterial)
            } else {
                RoundedRectangle(cornerRadius: DS.Radius.lg)
                    .fill(theme.card)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.lg))
        .shadow(
            color: Color.black.opacity(0.2),
            radius: 16, x: 0, y: 8
        )
        .padding(.horizontal, DS.Spacing.xl)
        .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { tooltipHeight = $0 }
        // El hueco que puede ocupar, sin fondo: la tarjeta mide lo suyo, centrada en él.
        .frame(maxHeight: max(0, proxy.size.height - safeArea.top - safeArea.bottom - CoachMarkLayout.screenMargin * 2))
        .position(
            x: proxy.size.width / 2,
            y: tooltipCenterY(step: step, targetFrame: targetFrame, isAbove: isAbove)
        )
    }

    private func tooltipText(_ step: CoachMarkStep) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            Text(step.title)
                .font(DS.Typography.headline)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)

            Text(step.message)
                .font(DS.Typography.body)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func tooltipCenterY(step: CoachMarkStep, targetFrame: CGRect, isAbove: Bool) -> CGFloat {
        CoachMarkTooltipLogic.centerY(
            target: targetFrame, isAbove: isAbove, tooltipHeight: tooltipHeight,
            safeTop: safeArea.top, safeBottom: proxy.size.height - safeArea.bottom,
            hugsTarget: step.advancesByAction || dynamicTypeSize > .large,
            fixedGap: CoachMarkLayout.tooltipGap, hugGap: step.spotlightPadding + DS.Spacing.md,
            screenMargin: step.advancesByAction ? DS.Spacing.xl : CoachMarkLayout.screenMargin)
    }

    private var skipButton: some View {
        Button {
            dismissAndComplete(skipped: true)
        } label: {
            Text(L10n.TipKit.skip)
                .font(DS.Typography.labelSmall)
                .foregroundStyle(.secondary)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("coach_mark_skip")
    }

    @ViewBuilder
    private func actionButtons(_ step: CoachMarkStep) -> some View {
        HStack(spacing: DS.Spacing.sm) {
            if let secondary = step.secondaryLabel {
                Button {
                    guard !isTransitioning else { return }
                    onSecondary?(step.id)
                } label: {
                    Text(secondary)
                        .font(DS.Typography.bodyBold)
                        .foregroundStyle(.thAccentText)
                        .padding(.horizontal, DS.Spacing.md)
                        .padding(.vertical, DS.Spacing.sm)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("coach_mark_secondary")
            }

            // Next / Done button
            if step.showsPrimaryButton {
                Button {
                    advance()
                } label: {
                    Text(step.primaryLabel ?? (currentIndex < steps.count - 1 ? L10n.TipKit.next : L10n.TipKit.done))
                        .font(DS.Typography.bodyBold)
                        .foregroundStyle(.thOnAccent)
                        .padding(.horizontal, DS.Spacing.lg)
                        .padding(.vertical, DS.Spacing.sm)
                        .background(theme.accent)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("coach_mark_primary")
            }
        }
    }

    // MARK: - Navigation

    private func advance() {
        guard !isTransitioning else { return }
        if currentIndex < steps.count - 1 {
            // The spotlight shape animates automatically via animatableData
            currentIndex += 1
        } else {
            dismissAndComplete()
        }
    }

    private func dismissAndComplete(skipped: Bool = false) {
        isTransitioning = true
        showTooltip = false
        isVisible = false
        Task {
            // Lo que dura el fundido de salida (`DS.Animation.appear`) antes de desmontar el overlay.
            do {
                try await Task.sleep(for: .seconds(reduceMotion ? 0.05 : DS.Animation.normal + 0.05))
            } catch {
                // Cancelada: se cierra igual, sin esperar al fundido.
                #if DEBUG
                print("CoachMarkOverlay: cierre sin esperar al fundido: \(error)")
                #endif
            }
            isPresented = false
            if skipped, let onSkip { onSkip() } else { onComplete() }
        }
    }
}

// MARK: - View Modifier

extension View {
    /// Attaches a coach mark tour overlay to this view.
    /// The view must contain children with `.coachMarkAnchor("id")` matching the step IDs.
    /// Pass a `ScrollViewProxy` to auto-scroll to off-screen targets.
    ///
    /// Panel progresivo (acuerdo de Jürgen del 19-nov-2026): con Primeros pasos a medias no sale ningún coach mark (el
    /// tour de Ajustes, el de Pro, el del flujo de caja…). Solo la guía que ES parte de un paso (`partOfPrimerosPasos`, la
    /// de Nuevo registro en «Aprender a registrar»). El tour no se da por visto: sale cuando termine Primeros pasos.
    func coachMarkOverlay(
        steps: [CoachMarkStep],
        isPresented: Binding<Bool>,
        currentIndex: Binding<Int>,
        scrollProxy: ScrollViewProxy? = nil,
        partOfPrimerosPasos: Bool = false,
        onSkip: (() -> Void)? = nil,
        onSecondary: ((String) -> Void)? = nil,
        onComplete: @escaping () -> Void
    ) -> some View {
        self.overlayPreferenceValue(CoachMarkAnchorKey.self) { anchors in
            if isPresented.wrappedValue,
               partOfPrimerosPasos || !SetupChecklistManager.shared.isPrimerosPasosShown {
                // El lienzo ignora el área segura (el oscurecido va a pantalla entera); la tarjeta no: sus márgenes —barra de
                // arriba y de pestañas incluidas— se leen fuera, porque dentro ya no existen.
                GeometryReader { outer in
                    GeometryReader { proxy in
                        CoachMarkOverlay(
                            steps: steps,
                            anchors: anchors,
                            proxy: proxy,
                            safeArea: outer.safeAreaInsets,
                            scrollProxy: scrollProxy,
                            currentIndex: currentIndex,
                            isPresented: isPresented,
                            onSkip: onSkip,
                            onComplete: onComplete,
                            onSecondary: onSecondary
                        )
                    }
                    .ignoresSafeArea()
                }
            }
        }
    }
}
