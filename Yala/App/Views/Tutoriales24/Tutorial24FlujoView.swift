//
//  Tutorial24FlujoView.swift
//  Yala
//
//  Lo que abre una fila de «Aprende Yala» (tutoriales 2.4, parte 1). Según el tutorial:
//  - correo y Apple Pay: la guía de Integraciones tal cual (`IntegracionGuiaView`); el del correo, si lleva 2 días
//    esperando sin que llegue nada, enseña antes las tres causas habituales (`Tutorial24CorreoNoLlegaView`);
//  - el resto: la historia corta de tres partes de Primeros pasos (`TutorialStoryPage`) y luego los pasos, con el marco
//    de las guías de Integraciones (`Tutorial24GuiaView`). Con avance guardado se vuelve directo al paso donde quedó.
//

import SwiftUI

struct Tutorial24FlujoView: View {
    let tutorial: Tutorial24

    var body: some View {
        switch tutorial.modo {
        case .integracion(let guia):
            if tutorial == .correo {
                Tutorial24CorreoView()
            } else {
                IntegracionGuiaView(guia)
            }
        case .historiaYPasos:
            Tutorial24HistoriaYPasosView(tutorial: tutorial)
        case .pronto:
            // La fila no abre nada; por si un enlace lo pidiera, se vuelve atrás sin pintar nada roto.
            EmptyView()
        }
    }
}

/// El del correo: la guía de Integraciones, salvo que lleve 2 días esperando sin aviso.
private struct Tutorial24CorreoView: View {
    @State private var muestraGuia: Bool

    init() {
        let espera = Tutorial24CorreoEspera.desde()
        let sinAyuda = espera.map { Date.now.timeIntervalSince($0) < Tutorial24Logica.esperaAntesDeAyudar } ?? true
        _muestraGuia = State(initialValue: sinAyuda)
    }

    var body: some View {
        if muestraGuia {
            IntegracionGuiaView(.correos)
        } else {
            Tutorial24CorreoNoLlegaView(alVolverALaGuia: {
                // Revisar los pasos vuelve a contar los 2 días desde que llegue otra vez al último.
                Tutorial24CorreoEspera.olvidar()
                muestraGuia = true
            })
        }
    }
}

private struct Tutorial24HistoriaYPasosView: View {
    let tutorial: Tutorial24

    @State private var enLosPasos: Bool
    @State private var parte = 0

    init(tutorial: Tutorial24) {
        self.tutorial = tutorial
        // Con avance guardado («Salir» guarda), se vuelve directo al paso donde quedó, como las guías de Integraciones.
        _enLosPasos = State(initialValue: IntegracionGuiaProgresoStore.tieneAvance(tutorial.progresoID))
    }

    var body: some View {
        if enLosPasos {
            Tutorial24GuiaView(tutorial: tutorial, alVolverALaHistoria: { enLosPasos = false })
        } else {
            Tutorial24HistoriaView(tutorial: tutorial, parte: $parte, alEmpezar: { enLosPasos = true })
        }
    }
}

/// La historia corta: tres partes que avanzan solas (no con VoiceOver ni con Reducir movimiento: `TutorialStoryPage`)
/// y «Empezar» abajo.
struct Tutorial24HistoriaView: View {
    let tutorial: Tutorial24
    @Binding var parte: Int
    let alEmpezar: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.yalaTheme) private var theme
    @ScaledMetric(relativeTo: .largeTitle) private var lado: CGFloat = 88 // A11Y-DT: @ScaledMetric

    var body: some View {
        TutorialStoryPage(
            eyebrow: L10n.Tutoriales24.rowTitle(tutorial),
            count: Tutorial24Pasos.partesDeLaHistoria,
            part: $parte,
            onAdvancePastLast: alEmpezar,
            onBack: { dismiss() },
            content: { indice in parteView(indice) },
            footer: {
                YalaPrimaryButton(L10n.Tutoriales24.storyStart, action: alEmpezar)
                    .accessibilityIdentifier("tutorial24_story_start")
                    .primerosPasosButtonText()
            }
        )
        .padding(.horizontal, DS.Spacing.lg)
        .yalaScreenBackground(.subtle)
        .toolbarVisibility(.hidden, for: .navigationBar)
    }

    private func parteView(_ indice: Int) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.lg) {
            Image(systemName: Self.iconoDeParte(tutorial, indice))
                .font(DS.Typography.amountLarge)
                .foregroundStyle(theme.onAccent)
                .frame(width: lado, height: lado)
                .background(RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous).fill(tutorial.color))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                Text(L10n.Tutoriales24.storyTitle(tutorial, indice + 1))
                    .font(DS.Typography.welcomeHeadline)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text(L10n.Tutoriales24.storyBody(tutorial, indice + 1))
                    .font(DS.Typography.body)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, DS.Spacing.md)
    }

    /// El dibujo de cada parte: el icono del tutorial en la primera, y el de sus pasos en las otras dos.
    static func iconoDeParte(_ tutorial: Tutorial24, _ indice: Int) -> String {
        let pasos = Tutorial24Pasos.pasos(tutorial)
        guard indice > 0, indice - 1 < pasos.count else { return tutorial.icono }
        return pasos[min(indice, pasos.count - 1)].icono
    }
}
