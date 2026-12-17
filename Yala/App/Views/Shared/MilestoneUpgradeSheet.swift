//
//  MilestoneUpgradeSheet.swift
//  Yala
//
//  Celebratory sheet shown at transaction count milestones for Free users.
//

import SwiftUI

struct MilestoneUpgradeSheet: View {

    // MARK: - Environment

    @Environment(\.dismiss) private var dismiss
    @Environment(\.yalaTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppPreferences.self) private var appPreferences

    // MARK: - Properties

    let milestone: Int

    // MARK: - State

    @State private var showSubscription = false
    @State private var animateNumber = false
    /// En un iPhone SE la hoja no da para los huecos de siempre y la frase entera: se aprietan los huecos.
    @State private var hojaBaja = false

    // MARK: - Body

    var body: some View {
        NavigationStack {
            VStack(spacing: hojaBaja ? DS.Spacing.lg : DS.Spacing.xxl) {
                Spacer(minLength: hojaBaja ? DS.Spacing.none : nil)

                // Hero: anillo de progreso hacia el siguiente hito (UX 2.2 · L5-13, variante 3). Sin degradado ni
                // halo: el número va sólido y el anillo dice qué viene después.
                VStack(spacing: DS.Spacing.sm) {
                    ZStack {
                        Circle()
                            .stroke(Color.secondary.opacity(DS.Opacity.subtle), lineWidth: 12)
                        Circle()
                            .trim(from: 0, to: animateNumber ? progress.fraction : 0)
                            .stroke(theme.accent, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                            .rotationEffect(.degrees(-90))

                        Text("\(milestone)")
                            .font(.system(size: 56, weight: .bold, design: .rounded)) // A11Y-DT: decorative milestone number, fixed layout
                            .foregroundStyle(.thPrimaryText)
                            .scaleEffect(animateNumber ? 1.0 : 0.5)
                            .opacity(animateNumber ? 1.0 : 0)
                    }
                    .frame(width: hojaBaja ? 112 : 140, height: hojaBaja ? 112 : 140)
                    // Yala IA celebra asomada al anillo (punto 14 de la mascota, card YAL-453). Arriba a la derecha,
                    // fuera de la cifra. Es la única de la hoja: puede moverse.
                    .overlay(alignment: .topTrailing) {
                        if conMascota {
                            MascotaGota(estado: .hito, lado: 48, paleta: MascotaPaleta(tema: theme), animada: true)
                                .offset(x: 26, y: -18)
                        }
                    }
                    .accessibilityHidden(true)

                    if let next = progress.nextMilestone {
                        Text(L10n.Milestone.nextGoal(next))
                            .font(DS.Typography.caption)
                            .foregroundStyle(.thSecondaryText)
                    }
                }
                .onAppear {
                    // En hoja sí anima; con Reducir movimiento, sin animación (card oxyr).
                    dsWithAnimation(reduceMotion, .spring(response: 0.8, dampingFraction: 0.8)) {
                        animateNumber = true
                    }
                }

                // Title
                Text(L10n.Milestone.title(milestone))
                    .font(.title2.bold())
                    .foregroundStyle(.thPrimaryText)
                    .multilineTextAlignment(.center)

                // Contextual message
                Text(milestoneMessage)
                    .font(DS.Typography.body)
                    .foregroundStyle(.thSecondaryText)
                    .multilineTextAlignment(.center)
                    // En el iPhone SE la frase se cortaba con «…» aunque hubiera sitio (los espaciadores ceden antes).
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, DS.Spacing.xl)

                // Features highlight
                VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                    // A11Y-DM: paleta decorativa por feature (colores de sistema, adaptan a Dark Mode)
                    featureRow(icon: "waveform.badge.mic", text: L10n.Subscription.featureVoice, color: .hotPink)
                    featureRow(icon: "sparkles", text: L10n.FeatureGate.smartInsightsAI, color: .purple)
                    featureRow(icon: "building.columns.fill", text: L10n.Milestone.unlimitedAccounts, color: .blue)
                }
                .padding(DS.Spacing.lg)
                .background(.thCard)
                .clipShape(RoundedRectangle(cornerRadius: DS.Radius.lg))
                .overlay(
                    RoundedRectangle(cornerRadius: DS.Radius.lg)
                        .stroke(Color.primary.opacity(0.05), lineWidth: 1)
                )
                .padding(.horizontal, DS.Spacing.lg)

                Spacer(minLength: hojaBaja ? DS.Spacing.none : nil)

                // Buttons
                VStack(spacing: DS.Spacing.md) {
                    // «Probar Pro gratis» o «Pasarme a Pro» (UX 2.2 · L17-4).
                    YalaPrimaryButton(ProPresentation.upgradeButtonTitle) {
                        showSubscription = true
                    }

                    Button(L10n.Milestone.notNow) {
                        dismiss()
                    }
                    .accessibilityIdentifier("milestone_not_now")
                    .font(DS.Typography.body)
                    .foregroundStyle(.thSecondaryText)
                }
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.bottom, hojaBaja ? DS.Spacing.sm : DS.Spacing.xxl)
            }
            .onGeometryChange(for: Bool.self) { $0.size.height < 700 } action: { hojaBaja = $0 }
            .yalaScreenBackground(.subtle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    YalaToolbarButton(systemName: "xmark", label: L10n.Action.close) {
                        dismiss()
                    }
                }
            }
        }
        .onAppear {
            // One-shot quemado al presentarse de verdad — los productores solo
            // emiten el intent; si el sheet nunca aparece, el milestone no se
            // pierde (markMilestoneShown es idempotente ante doble onAppear).
            ProUpsellService.shared.markMilestoneShown(milestone)
        }
        // Tras comprar, el paywall se cierra solo y esta hoja también: no queda nada de Pro por cerrar (UX 2.2 · L17-9).
        .sheet(isPresented: $showSubscription, onDismiss: {
            if FeatureGateService.shared.isProUser { dismiss() }
        }) {
            NavigationStack {
                SubscriptionView(source: "milestone")
            }
        }
    }

    // MARK: - Subviews

    private func featureRow(icon: String, text: String, color: Color) -> some View {
        HStack(spacing: DS.Spacing.md) {
            Image(systemName: icon)
                .font(DS.Typography.labelSmall.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .background(
                    RoundedRectangle(cornerRadius: 7)
                        .fill(color)
                )

            Text(text)
                .font(DS.Typography.body)
                .foregroundStyle(.thPrimaryText)

            Spacer()

            Image(systemName: "checkmark.circle.fill")
                .font(DS.Typography.body)
                .foregroundStyle(.thAccentText)
        }
    }

    // MARK: - Helpers

    private var progress: MilestoneProgress { MilestoneProgress(milestone: milestone) }

    private var conMascota: Bool { appPreferences.muestraMascota(en: .presupuestosHitos) }

    private var milestoneMessage: String {
        // Con Yala IA, sin «¡Impresionante!» ni «Eres un experto» (punto 14): el de 10 ya no compara y se queda.
        if conMascota, milestone == 50 { return MascotaPresupuestosText.Hito.mensaje50 }
        if conMascota, milestone >= 100 { return MascotaPresupuestosText.Hito.mensaje100 }
        switch milestone {
        case 10:
            return L10n.Milestone.message10
        case 50:
            return L10n.Milestone.message50
        default:
            return L10n.Milestone.message100
        }
    }
}

// MARK: - L10n Extension

extension L10n {
    enum Milestone {
        static func title(_ count: Int) -> String {
            String(
                format: NSLocalizedString("milestone.title", comment: ""),
                count
            )
        }
        static var message10: String {
            NSLocalizedString("milestone.message10", comment: "Milestone 10 message")
        }
        static var message50: String {
            NSLocalizedString("milestone.message50", comment: "Milestone 50 message")
        }
        static var message100: String {
            NSLocalizedString("milestone.message100", comment: "Milestone 100 message")
        }
        static var notNow: String {
            NSLocalizedString("milestone.notNow", comment: "Not now button")
        }
        static var unlimitedAccounts: String {
            NSLocalizedString("milestone.unlimitedAccounts", comment: "Unlimited accounts feature")
        }
        /// «Siguiente meta: 50 registros» bajo el anillo (UX 2.2 · L5-13).
        static func nextGoal(_ count: Int) -> String {
            String(format: NSLocalizedString("milestone.nextGoal", comment: "Next milestone under the progress ring"), count)
        }
    }
}

/// Cuánto llena el anillo del hito y cuál es el siguiente (UX 2.2 · L5-13). Los hitos son los de `ProUpsellService`.
nonisolated struct MilestoneProgress: Equatable {
    static let milestones = [10, 50, 100]

    let milestone: Int

    /// El siguiente hito, o `nil` en el último.
    var nextMilestone: Int? {
        Self.milestones.first { $0 > milestone }
    }

    /// 10 de 50 → 0,2. En el último hito, lleno.
    var fraction: CGFloat {
        guard let next = nextMilestone, next > 0 else { return 1 }
        return min(1, max(0, CGFloat(milestone) / CGFloat(next)))
    }
}

// MARK: - Preview

#Preview {
    MilestoneUpgradeSheet(milestone: 50)
}
