//
//  Tutorial24GuiaView.swift
//  Yala
//
//  Los pasos de un tutorial de «Aprende Yala» con el marco de las guías de Integraciones (condición de Jürgen del 8-dic:
//  «que sigan la línea de las guías de Integraciones»): arriba «Salir» (guarda el avance), el nombre, «x de n» y las
//  rayitas que llevan a un paso ya visto; en medio, en qué app se hace, el dibujo, el nombre exacto de lo que se toca y
//  «¿Tienes problemas?»; abajo, siempre, «‹ Atrás» y «Siguiente ›». El avance va con `IntegracionGuiaProgreso` y
//  `IntegracionGuiaProgresoStore`, los mismos de Integraciones.
//
//  El último paso, «Hazlo en tu app», lleva a la pantalla real y pone encima la guía de foco de Primeros pasos
//  (`PlaceGuide`) donde la hay. Solo celebra lo hecho de verdad: cuando los datos lo prueban (`Tutorial24Logica`).
//

import SwiftData
import SwiftUI

struct Tutorial24GuiaView: View {
    let tutorial: Tutorial24
    let alVolverALaHistoria: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.yalaTheme) private var theme
    @ScaledMetric(relativeTo: .body) private var rayitaAlto: CGFloat = 6 // A11Y-DT: @ScaledMetric

    @State private var progreso: IntegracionGuiaProgreso
    @State private var muestraProblemas = false

    init(tutorial: Tutorial24, alVolverALaHistoria: @escaping () -> Void) {
        self.tutorial = tutorial
        self.alVolverALaHistoria = alVolverALaHistoria
        let total = Tutorial24Pasos.pasos(tutorial).count + 1
        _progreso = State(initialValue: IntegracionGuiaProgresoStore.cargar(tutorial.progresoID, total: total))
    }

    private var pasos: [Tutorial24Paso] { Tutorial24Pasos.pasos(tutorial) }
    private var total: Int { pasos.count + 1 }
    private var enElUltimo: Bool { progreso.actual >= pasos.count }

    var body: some View {
        contenido
            .safeAreaBar(edge: .top) { rayitas }
            .yalaScreenBackground(.subtle)
            .navigationTitle(L10n.Tutoriales24.rowTitle(tutorial))
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden(true)
            .toolbar { barra }
            .sheet(isPresented: $muestraProblemas) { Tutorial24ProblemasSheet(tutorial: tutorial) }
            .onChange(of: progreso) { _, nuevo in IntegracionGuiaProgresoStore.guardar(nuevo, progresoID: tutorial.progresoID) }
    }

    @ViewBuilder
    private var contenido: some View {
        if enElUltimo {
            Tutorial24HazloView(
                tutorial: tutorial,
                alVolver: { mover { $0.atras() } },
                alDejarParaDespues: salir,
                alTerminar: terminar,
                alTenerProblemas: { muestraProblemas = true })
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.Spacing.lg) {
                    // La cabecera de Yala IA (pieza 4 de la mascota): una vez, arriba del primer paso.
                    if progreso.esPrimero, let tema = MascotaCabeceraTema.de(tutorial: tutorial) {
                        MascotaCabeceraTutorial(tema: tema)
                    }
                    Tutorial24PasoView(paso: pasos[progreso.actual], alTenerProblemas: { muestraProblemas = true })
                        .id(pasos[progreso.actual].id)
                }
                    .padding(.horizontal, DS.Spacing.lg)
                    .padding(.vertical, DS.Spacing.lg)
                    .frame(maxWidth: DS.Adaptive.readableWidth)
                    .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
            .safeAreaBar(edge: .bottom) { botonesDeAbajo }
            .scrollEdgeEffectStyle(.hard, for: .bottom)
        }
    }

    @ToolbarContentBuilder
    private var barra: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            YalaToolbarTextButton(L10n.IntegracionesGuias24.exit, action: salir)
                .accessibilityHint(L10n.IntegracionesGuias24.exitHint)
                .accessibilityIdentifier("tutorial24_exit")
        }
        ToolbarItem(placement: .principal) {
            VStack(spacing: 0) {
                Text(L10n.Tutoriales24.rowTitle(tutorial))
                    .font(DS.Typography.bodyBold)
                    .foregroundStyle(.thPrimaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .accessibilityIdentifier("tutorial24_guide_\(tutorial.rawValue)")
                Text(L10n.IntegracionesGuias24.stepOf(progreso.numero, total))
                    .font(DS.Typography.labelSmall)
                    .foregroundStyle(.thSecondaryText)
                    .monospacedDigit()
                    .accessibilityIdentifier("tutorial24_step_of")
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
        }
    }

    // MARK: - Arriba

    /// Las rayitas, como las de Integraciones: la de ahora en el acento, las vistas más suaves y se tocan.
    private var rayitas: some View {
        HStack(spacing: DS.Spacing.xs) {
            ForEach(0..<total, id: \.self) { indice in
                Button {
                    mover { $0.saltar(a: indice) }
                } label: {
                    Capsule()
                        .fill(colorRayita(indice))
                        .frame(height: rayitaAlto)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!progreso.puedeSaltar(a: indice))
                .accessibilityLabel(progreso.puedeSaltar(a: indice)
                                    ? L10n.IntegracionesGuias24.dotSeen(indice + 1)
                                    : L10n.IntegracionesGuias24.dotNotYet(indice + 1))
                .accessibilityAddTraits(indice == progreso.actual ? .isSelected : [])
                .accessibilityIdentifier("tutorial24_dot_\(indice)")
            }
        }
        .padding(.horizontal, DS.Spacing.lg)
        .frame(maxWidth: DS.Adaptive.readableWidth)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(L10n.IntegracionesGuias24.dots)
    }

    private func colorRayita(_ indice: Int) -> AnyShapeStyle {
        if indice == progreso.actual { return AnyShapeStyle(theme.accent) }
        if indice <= progreso.maxVisto { return AnyShapeStyle(theme.accent.opacity(0.4)) }
        return AnyShapeStyle(.quaternary)
    }

    // MARK: - Abajo

    private var botonesDeAbajo: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: DS.Spacing.md) { atras; siguiente }
            VStack(spacing: DS.Spacing.sm) { siguiente; atras }
        }
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.vertical, DS.Spacing.sm)
        .frame(maxWidth: DS.Adaptive.readableWidth)
        .frame(maxWidth: .infinity)
    }

    /// En el primer paso, «Atrás» vuelve a la historia (en Integraciones no hay nada antes y se apaga).
    private var atras: some View {
        YalaSecondaryButton(L10n.IntegracionesGuias24.back, icon: "chevron.left") {
            if progreso.esPrimero { alVolverALaHistoria() } else { mover { $0.atras() } }
        }
        .accessibilityIdentifier("tutorial24_back")
    }

    private var siguiente: some View {
        YalaPrimaryButton(L10n.IntegracionesGuias24.next, icon: nil) {
            mover { $0.siguiente() }
        }
        .accessibilityIdentifier("tutorial24_next")
    }

    // MARK: - Avance

    private func mover(_ cambio: (inout IntegracionGuiaProgreso) -> Void) {
        var nuevo = progreso
        cambio(&nuevo)
        guard nuevo != progreso else { return }
        DS.Haptic.selection()
        dsWithAnimation(reduceMotion, .easeOut(duration: DS.Animation.normal)) {
            progreso = nuevo
        }
    }

    /// «Salir» y «Lo hago después»: el avance queda guardado.
    private func salir() {
        IntegracionGuiaProgresoStore.guardar(progreso, progresoID: tutorial.progresoID)
        dismiss()
    }

    /// Hecho y celebrado: el tutorial queda para repasarlo desde el principio, como las guías de Integraciones.
    private func terminar() {
        IntegracionGuiaProgresoStore.borrar(tutorial.progresoID)
        Tutorial24Celebracion.olvidar(tutorial)
        dismiss()
    }
}

// MARK: - Un paso

/// Un paso dentro de Yala (o de la pantalla de inicio): en qué app, el dibujo, el título con el nombre exacto de lo que
/// se toca, el cuerpo y «¿Tienes problemas?». Mismo orden y mismas piezas que `IntegracionGuiaPasoView`.
struct Tutorial24PasoView: View {
    let paso: Tutorial24Paso
    let alTenerProblemas: () -> Void

    @Environment(\.yalaTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.lg) {
            enLaApp
            IntegracionGuiaDibujoView(dibujo: .accion, app: paso.app == .yala ? .yala : .ajustes, simbolo: paso.icono)
                .frame(maxWidth: .infinity)
            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                Text(L10n.Tutoriales24.stepTitle(paso))
                    .font(DS.Typography.title2)
                    .foregroundStyle(.thPrimaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("tutorial24_step_title")
                Text(L10n.Tutoriales24.stepBody(paso))
                    .font(DS.Typography.body)
                    .foregroundStyle(.thSecondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("tutorial24_step_body")
            }
            Tutorial24BotonProblemas(accion: alTenerProblemas)
        }
    }

    private var enLaApp: some View {
        HStack(spacing: DS.Spacing.xs) {
            Circle()
                .fill(IntegracionGuiaDibujoView.color(paso.app == .yala ? .yala : .ajustes, acento: theme.accent))
                .frame(width: 8, height: 8)
                .accessibilityHidden(true)
            Text(paso.app == .yala
                 ? L10n.IntegracionesGuias24.inApp(L10n.IntegracionesGuias24.appName(.yala))
                 : L10n.Tutoriales24.appHomeScreen)
                .font(DS.Typography.labelSmall.weight(.semibold))
                .foregroundStyle(.thSecondaryText)
        }
        .padding(.horizontal, DS.Spacing.sm)
        .padding(.vertical, DS.Spacing.xs)
        .background(.thCard, in: Capsule())
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("tutorial24_step_app")
    }
}

/// «¿Tienes problemas?», con el texto y la forma de las guías de Integraciones.
struct Tutorial24BotonProblemas: View {
    let accion: () -> Void

    var body: some View {
        Button(action: accion) {
            Text(L10n.IntegracionesGuias24.problems)
                .font(DS.Typography.subheadline)
                .underline()
                .foregroundStyle(.thPrimaryText)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("tutorial24_problems")
    }
}
