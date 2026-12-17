//
//  LimitReachedBanner.swift
//  Yala
//
//  Banner shown when user has reached free tier limit for accounts/budgets.
//

import SwiftUI

struct LimitReachedBanner: View {

    // MARK: - Environment

    @Environment(\.yalaTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(AppPreferences.self) private var appPreferences
    /// La Gota del (i) crece con la letra, como el símbolo al que sustituye, hasta el tope de 64 pt de las pantallas de uso.
    @ScaledMetric(relativeTo: .body) private var ladoGotaInfo: CGFloat = 20

    // MARK: - Properties

    let feature: ProFeature
    let currentCount: Int
    let onUpgrade: () -> Void

    // MARK: - Body

    var body: some View {
        if feature == .budgets, let limit = feature.freeLimit {
            budgetsNeutralBanner(limit: limit)
        } else {
            alertBanner
        }
    }

    /// Presupuestos (UX 2.2 · L9-9): informa sin alarmar. Sin rojo ni estrella con brillo, y la cifra es el límite del
    /// plan, no «6 de 3».
    private func budgetsNeutralBanner(limit: Int) -> some View {
        Group {
            // A tamaños de accesibilidad, el icono arriba, el texto a todo lo ancho y «Ver Pro» debajo: en una fila, en el
            // SE con el mayor tamaño el texto se partía en sílabas («presu-pues-tos», barrido final de 2.3.1, H2). A
            // tamaño normal, la fila de siempre.
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                    budgetsInfoIcon
                    budgetsBannerText(limit: limit)
                    budgetsSeeProButton
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(spacing: DS.Spacing.md) {
                    budgetsInfoIcon
                    budgetsBannerText(limit: limit)
                    Spacer(minLength: DS.Spacing.sm)
                    budgetsSeeProButton
                }
            }
        }
        .padding(DS.Spacing.md)
        .background(
            RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous)
                .fill(Color(.tertiarySystemFill))
        )
        .accessibilityIdentifier("budgets_free_plan_banner")
    }

    /// El (i) del aviso del plan gratuito: la Gota de Yala IA en reposo con la mascota encendida (pieza 10 de la mascota);
    /// apagada, el (i) de siempre. No es una hoja de cobro ni de cancelación, ni lleva cuenta atrás: el aviso solo informa.
    @ViewBuilder private var budgetsInfoIcon: some View {
        if appPreferences.muestraMascota(en: .ayuda) {
            MascotaInfoCirculo(lado: min(ladoGotaInfo, MascotaReglas.topeEnUso), variante: .gotaSola)
        } else {
            Image(systemName: "info.circle")
                .font(DS.Typography.body)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
        }
    }

    private func budgetsBannerText(limit: Int) -> some View {
        Text(L10n.UXL9.freePlanBanner(limit))
            .font(DS.Typography.subheadline)
            .foregroundStyle(.thPrimaryText)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var budgetsSeeProButton: some View {
        Button {
            onUpgrade()
        } label: {
            Text(L10n.UXL9.seePro)
                .font(DS.Typography.labelSmall)
                .foregroundStyle(.thAccentText)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("budgets_free_plan_see_pro")
    }

    private var alertBanner: some View {
        HStack(spacing: DS.Spacing.md) {
            Image(systemName: "exclamationmark.circle.fill")
                .font(DS.Typography.title)
                .foregroundStyle(DS.Semantic.warningForeground)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(L10n.FeatureGate.limitReachedTitle)
                    .font(DS.Typography.headline)
                    .foregroundStyle(.thPrimaryText)

                if let limit = feature.freeLimit {
                    Text(L10n.FeatureGate.limitInfo(currentCount, limit))
                        .font(DS.Typography.caption)
                        .foregroundStyle(.thSecondaryText)
                }
            }

            Spacer()

            Button {
                onUpgrade()
            } label: {
                HStack(spacing: DS.Spacing.xs) {
                    YalaSpark(size: .small, animated: false)
                    // «Probar Pro gratis» o «Pasarme a Pro»: «Actualizar» sonaba a la App Store (UX 2.2 · L17-4).
                    Text(ProPresentation.upgradeButtonTitle)
                        .font(DS.Typography.labelSmall)
                }
                .foregroundStyle(.thOnAccent)
                .padding(.horizontal, DS.Spacing.md)
                .padding(.vertical, DS.Spacing.xs)
                .background(theme.accent)
                .clipShape(Capsule())
            }
        }
        .padding(DS.Spacing.md)
        .background(DS.Semantic.warningBackground)
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
    }
}

// MARK: - Preview

#Preview {
    VStack(spacing: DS.Spacing.xl) {
        LimitReachedBanner(
            feature: .accounts,
            currentCount: 2
        ) {}

        LimitReachedBanner(
            feature: .budgets,
            currentCount: 3
        ) {}
    }
    .padding()
    .previewAppPreferences()
}
