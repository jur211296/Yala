//
//  Tutorial24HazloView.swift
//  Yala
//
//  El último paso de un tutorial de «Aprende Yala»: «Hazlo en tu app». Como el último paso de las guías de Integraciones
//  (`IntegracionGuiaEscuchaView`): espera a que se haga lo que enseña y lo celebra con confeti. Aquí lo que se espera no
//  es un gasto en la Bandeja sino lo que enseña el tutorial, leído de los datos (`Tutorial24Logica.estaHecho`).
//
//  «Llévame ahí» cierra Ajustes por el camino de «Hacerlo ahora» de los tutoriales de antes (`TutorialDoItNowAction`) y,
//  donde Primeros pasos tiene una guía de foco, la pone encima de la pantalla real con el nombre del tutorial y «x de n».
//

import SwiftData
import SwiftUI

struct Tutorial24HazloView: View {
    let tutorial: Tutorial24
    let alVolver: () -> Void
    let alDejarParaDespues: () -> Void
    let alTerminar: () -> Void
    let alTenerProblemas: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.yalaTheme) private var theme
    @Environment(\.tutorialDoItNow) private var tutorialDoItNow
    @ScaledMetric(relativeTo: .largeTitle) private var anillo: CGFloat = 96 // A11Y-DT: @ScaledMetric

    @State private var hecho: Bool?
    @State private var estabaPendiente = false
    @State private var latido = false

    var body: some View {
        Group {
            switch (hecho, estabaPendiente) {
            case (true?, true): celebracion
            case (true?, false): yaHecho
            default: esperando
            }
        }
        .task { await medir() }
        // Al volver a Yala (de poner el widget en la pantalla de inicio, por ejemplo), se mira otra vez.
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            Task { await medir() }
        }
    }

    /// Lee los datos. Si al llegar aquí no estaba hecho, lo anota: así lo que se haga después se celebra.
    private func medir() async {
        let widgets = tutorial == .inicio ? await Tutorial24Medicion.widgetsPuestos() : 0
        let datos = Tutorial24Medicion.medir(modelContext, widgetsPuestos: widgets)
        let ahora = Tutorial24Logica.estaHecho(tutorial, datos: datos)
        if !ahora { Tutorial24Celebracion.anotarPendiente(tutorial) }
        estabaPendiente = Tutorial24Celebracion.estabaPendiente(tutorial)
        hecho = ahora
    }

    // MARK: - Hazlo

    private var destino: Tutorial24Destino { Tutorial24Pasos.destino(tutorial) }

    private var esperando: some View {
        ScrollView {
            VStack(spacing: DS.Spacing.lg) {
                ZStack {
                    Circle()
                        .stroke(theme.accent.opacity(0.25), lineWidth: 6)
                        .frame(width: anillo * 1.35, height: anillo * 1.35)
                        .scaleEffect(latido ? 1.08 : 0.94)
                        .animation(latido ? .easeInOut(duration: 1.2).repeatForever(autoreverses: true) : nil,
                                   value: latido)
                    Image(systemName: tutorial.icono)
                        .font(DS.Typography.amountLarge)
                        .foregroundStyle(theme.onAccent)
                        .frame(width: anillo, height: anillo)
                        .background(Circle().fill(theme.accent))
                }
                .padding(.top, DS.Spacing.xl)
                .accessibilityHidden(true)
                Text(L10n.Tutoriales24.doTitle)
                    .font(DS.Typography.title2)
                    .foregroundStyle(.thPrimaryText)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("tutorial24_do_title")
                Text(destino == .fueraDeYala ? L10n.Tutoriales24.doBodyHomeScreen : L10n.Tutoriales24.doBody)
                    .font(DS.Typography.body)
                    .foregroundStyle(.thSecondaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, DS.Spacing.lg)
            .frame(maxWidth: DS.Adaptive.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaBar(edge: .bottom) { botonesDeEspera }
        .animaSoloVisible($latido, si: !reduceMotion)
    }

    private var botonesDeEspera: some View {
        VStack(spacing: DS.Spacing.sm) {
            if destino != .fueraDeYala, tutorialDoItNow != nil {
                YalaPrimaryButton(L10n.Tutoriales24.doGo, icon: "arrow.up.forward", action: llevarAhi)
                    .accessibilityIdentifier("tutorial24_do_go")
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: DS.Spacing.md) { volver; despues }
                VStack(spacing: DS.Spacing.sm) { despues; volver }
            }
            Tutorial24BotonProblemas(accion: alTenerProblemas)
        }
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.vertical, DS.Spacing.sm)
        .frame(maxWidth: DS.Adaptive.readableWidth)
        .frame(maxWidth: .infinity)
    }

    private var volver: some View {
        YalaSecondaryButton(L10n.IntegracionesGuias24.back, icon: "chevron.left", action: alVolver)
            .accessibilityIdentifier("tutorial24_back")
    }

    private var despues: some View {
        YalaSecondaryButton(L10n.Tutoriales24.doLater, action: alDejarParaDespues)
            .accessibilityIdentifier("tutorial24_do_later")
    }

    /// Cierra Ajustes y va a la pantalla. El avance ya está guardado en el último paso: al volver al tutorial, se ve
    /// aquí, y si ya lo hizo, la celebración.
    private func llevarAhi() {
        guard let tutorialDoItNow else { return }
        switch destino {
        case .hacerloAhora(let pantalla):
            tutorialDoItNow.perform(pantalla)
        case .guiaDePantalla(let guia):
            // Al Panel (todas las guías de foco empiezan ahí) y, ya con Ajustes cerrado, la guía encima.
            tutorialDoItNow.perform(.editPanel)
            let titulo = L10n.Tutoriales24.rowTitle(tutorial)
            Task { @MainActor in
                do {
                    try await Task.sleep(for: .milliseconds(900))
                } catch {
                    return
                }
                PlaceGuideCenter.shared.start(guia, fromTutorial: titulo)
            }
        case .fueraDeYala:
            break
        }
    }

    // MARK: - Hecho

    private var celebracion: some View {
        ZStack(alignment: .top) {
            final(titulo: L10n.Tutoriales24.doneTitle, cuerpo: L10n.Tutoriales24.doneBody(tutorial), id: "tutorial24_done")
            if !reduceMotion {
                ConfettiView()
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .onAppear {
            DS.Haptic.success()
            UIAccessibility.post(notification: .announcement, argument: L10n.Tutoriales24.doneTitle)
        }
    }

    /// Ya estaba hecho al abrirlo: no se felicita, se dice.
    private var yaHecho: some View {
        final(titulo: L10n.Tutoriales24.alreadyTitle, cuerpo: L10n.Tutoriales24.alreadyBody, id: "tutorial24_already")
    }

    private func final(titulo: String, cuerpo: String, id: String) -> some View {
        ScrollView {
            VStack(spacing: DS.Spacing.lg) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: anillo * 0.6)) // A11Y-DT: @ScaledMetric
                    .foregroundStyle(theme.accent)
                    .padding(.top, DS.Spacing.xl)
                    .accessibilityHidden(true)
                Text(titulo)
                    .font(DS.Typography.title)
                    .foregroundStyle(.thPrimaryText)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier(id)
                Text(cuerpo)
                    .font(DS.Typography.body)
                    .foregroundStyle(.thSecondaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, DS.Spacing.lg)
            .frame(maxWidth: DS.Adaptive.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaBar(edge: .bottom) {
            VStack(spacing: DS.Spacing.sm) {
                YalaPrimaryButton(L10n.Tutoriales24.finish, action: alTerminar)
                    .accessibilityIdentifier("tutorial24_finish")
                volver
            }
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.vertical, DS.Spacing.sm)
            .frame(maxWidth: DS.Adaptive.readableWidth)
            .frame(maxWidth: .infinity)
        }
    }
}
