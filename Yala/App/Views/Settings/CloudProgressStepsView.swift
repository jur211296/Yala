//
//  CloudProgressStepsView.swift
//  Yala
//
//  Los pasos con su cifra de «Activar la nube» y «Volver a iCloud» (opción B del lienzo, decisión de Jürgen del
//  2026-10-22; ticket `cloud-progress-shows-real-steps-and-counts`). Pinta lo que decide `CloudProgressStepsLogic`: un
//  check en lo hecho, un indicador que gira en lo que está en marcha —con su barra y su cifra si las tiene— y un círculo
//  vacío en lo que falta. Sin barra quieta: lo que se mueve es la cifra real o el indicador del paso.
//

import SwiftUI

struct CloudProgressStepsView: View {
    let title: String
    let steps: [CloudProgressStepsLogic.Step]

    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.dynamicTypeSize) private var tipoDeLetra

    /// La Gota chica baja de paso en paso (maqueta C3, card YAL-728). Con texto de accesibilidad no le queda sitio junto al
    /// texto (`MascotaReglas.ladoVisible` la esconde), así que va la lista de siempre, con su ruedita.
    private var conGota: Bool {
        appPreferences.muestraMascota(en: .vaciosErroresCarga) && !tipoDeLetra.isAccessibilitySize
    }

    var body: some View {
        VStack(alignment: .leading, spacing: conGota ? DS.Spacing.sm : DS.Spacing.lg) {
            Text(title)
                .font(conGota ? DS.Typography.title3 : DS.Typography.headline)
                .foregroundStyle(.primary)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("storage_steps_title")
            if conGota {
                let parada = HiloDeLaNubeLogica.parada(steps)
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(steps.enumerated()), id: \.offset) { indice, step in
                        CloudProgressStepRow(step: step, gota: .init(indice: indice, estaAqui: parada?.indice == indice))
                    }
                }
                .hiloDeLaNube(steps)
            } else {
                VStack(alignment: .leading, spacing: DS.Spacing.md) {
                    ForEach(Array(steps.enumerated()), id: \.offset) { _, step in
                        CloudProgressStepRow(step: step)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("storage_steps")
    }
}

private struct CloudProgressStepRow: View {
    /// Con la Gota: qué fila es y si la Gota está en ella. `nil`, la fila de siempre.
    struct Gota {
        let indice: Int
        let estaAqui: Bool
    }

    let step: CloudProgressStepsLogic.Step
    var gota: Gota?

    @Environment(\.yalaTheme) private var theme
    @ScaledMetric(relativeTo: .body) private var markerSize: CGFloat = 22

    /// El color de la barra: con la Gota, el del tema, como ella.
    private var tinteDeBarra: Color { gota == nil ? DS.Semantic.infoForeground : theme.accent }

    @ViewBuilder private var fila: some View {
        if let gota {
            HStack(spacing: DS.Spacing.md) {
                marcaConGota(gota)
                    .frame(width: HiloDeLaNubeLogica.anchoDeColumna)
                textos
            }
            .padding(.vertical, DS.Spacing.xs)
            .frame(minHeight: HiloDeLaNubeLogica.altoDeFila)
        } else {
            HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.md) {
                marker
                    .frame(width: markerSize, height: markerSize)
                    .alignmentGuide(.firstTextBaseline) { dimensions in dimensions[VerticalAlignment.center] + 5 }
                textos
            }
        }
    }

    /// La marca de la fila con la Gota: donde está ella no se pinta nada, y lo que falta es un punto en el hilo.
    private func marcaConGota(_ gota: Gota) -> some View {
        Group {
            if gota.estaAqui {
                Color.clear
            } else if step.state == .pending {
                Circle().fill(.tertiary).padding(5)
            } else {
                marker
            }
        }
        .frame(width: markerSize, height: markerSize)
        .anchorPreference(key: CentroDePasoDeLaNube.self, value: .center) { [gota.indice: $0] }
        .accessibilityHidden(true)
    }

    private var fuenteDelTitulo: Font {
        guard step.state == .active else { return DS.Typography.body }
        return gota == nil ? DS.Typography.bodyBold : DS.Typography.headline
    }

    private var textos: some View {
        VStack(alignment: .leading, spacing: gota == nil ? DS.Spacing.sm : DS.Spacing.xs) {
            Text(title)
                .font(fuenteDelTitulo)
                .foregroundStyle(step.state == .pending ? .secondary : .primary)
                .fixedSize(horizontal: false, vertical: true)
            if step.state == .active, let detail {
                Text(detail)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("storage_step_detail_\(identifier)")
            }
            countView
        }
    }

    var body: some View {
        fila
        .accessibilityElement(children: .contain)
        // El estado va en el identificador y no en `accessibilityValue`: VoiceOver leería «active» en inglés.
        .accessibilityIdentifier("storage_step_\(identifier)_\(stateDescription)")
    }

    @ViewBuilder private var marker: some View {
        switch step.state {
        case .done:
            Image(systemName: "checkmark.circle.fill")
                .resizable()
                .scaledToFit()
                .foregroundStyle(DS.Semantic.successForeground)
                .accessibilityHidden(true)
        case .active:
            ProgressView()
                .controlSize(.small)
                .tint(DS.Semantic.infoForeground)
                .accessibilityHidden(true)
        case .pending:
            Image(systemName: "circle")
                .resizable()
                .scaledToFit()
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder private var countView: some View {
        switch step.count {
        case let .uploaded(done, total, fraction):
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                ProgressView(value: fraction)
                    .tint(tinteDeBarra)
                    .accessibilityHidden(true)
                Text(L10n.Storage.Steps.uploadedCount(done, of: total))
                    .font(DS.Typography.captionMono)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("storage_step_count")
            }
        case let .pendingToICloud(count):
            Text(L10n.Storage.Steps.pendingCount(count))
                .font(DS.Typography.captionMono)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("storage_step_count")
        case let .wiped(count):
            Text(L10n.Storage.Steps.wipedCount(count))
                .font(DS.Typography.captionMono)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("storage_step_count")
        case nil:
            EmptyView()
        }
    }

    private var title: String {
        switch step.kind {
        case .connect:        return L10n.Storage.Steps.connect
        case .prepare:        return L10n.Storage.Steps.prepare
        case .upload:         return L10n.Storage.Steps.upload
        case .confirm:        return L10n.Storage.Steps.confirm
        case .waitICloud:     return L10n.Storage.Steps.waitICloud
        case .wipePrior:      return L10n.Storage.Steps.wipePrior
        case .bring:          return L10n.Storage.Steps.bring
        case .review:         return L10n.Storage.Steps.review
        case .uploadToICloud: return L10n.Storage.Steps.uploadToICloud
        }
    }

    /// La explicación del paso en marcha, solo donde lo que se espera es a iCloud.
    private var detail: String? {
        switch step.kind {
        case .waitICloud: return L10n.Storage.Steps.waitICloudDetail
        case .review:     return L10n.Storage.Steps.reviewDetail
        default:          return nil
        }
    }

    /// Los identificadores de XCUITest, uno por paso.
    private var identifier: String {
        switch step.kind {
        case .connect:        return "connect"
        case .prepare:        return "prepare"
        case .upload:         return "upload"
        case .confirm:        return "confirm"
        case .waitICloud:     return "waitICloud"
        case .wipePrior:      return "wipePrior"
        case .bring:          return "bring"
        case .review:         return "review"
        case .uploadToICloud: return "uploadToICloud"
        }
    }

    /// El estado, para los XCUITest.
    private var stateDescription: String {
        switch step.state {
        case .done:    return "done"
        case .active:  return "active"
        case .pending: return "pending"
        }
    }
}
