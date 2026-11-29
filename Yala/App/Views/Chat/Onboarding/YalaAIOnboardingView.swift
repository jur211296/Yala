//
//  YalaAIOnboardingView.swift
//  Yala
//
//  Cuatro pasos (UX 2.2 · lote 14, decisiones de Jürgen del 2026-10-15): qué es, qué hace, «Hazla a tu manera» (tono y
//  estilo juntos, L14-3) y «Antes de empezar» (el permiso de datos, L14-2). Antes eran cinco: tono y estilo iban en
//  pasos separados, el permiso salía en una alerta ANTES de la presentación y el último paso era «¡Todo listo!».
//
//  Cierre:
//  - onResult(.complete): «Aceptar y empezar» → la vista guarda el permiso; el launcher persiste la presentación y
//    abre el chat
//  - onResult(.close):    "X" topLeft → NO persiste nada (vuelve a aparecer, permiso incluido)
//

import SwiftUI

struct YalaAIOnboardingView: View {

    let launcher: YalaAIOnboardingLauncher
    var onResult: (YalaAIOnboardingResult) -> Void

    @Environment(\.yalaTheme) private var theme
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openURL) private var openURL

    @State private var currentStep: Step = .hero
    /// Con cuenta en la nube y el camino ampliado disponible, esta pantalla da también el permiso de la nube (opción A de
    /// Jürgen, 28-nov-2026): antes salía después, en la primera pregunta, como un segundo aviso seguido. Solo si aún no lo
    /// contestó: aceptado o rechazado en Ajustes, no se vuelve a pedir aquí.
    @State private var includesCloudExplore = YalaIAOnboardingConsentScope.includesCloudExplore(
        available: YalaIAChatRouting.cloudExploreAvailableNow(),
        consent: YalaIACloudExploreConsentStore.read())

    private enum Step: Int, CaseIterable {
        case hero = 1
        case capabilities = 2
        case personalize = 3
        case consent = 4
    }

    var body: some View {
        NavigationStack {
            ZStack {
                PanelBackgroundView()

                VStack(spacing: 0) {
                    stepContent
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .padding(.horizontal, DS.Spacing.lg)

                    ctaSection
                        .padding(.horizontal, DS.Spacing.lg)
                        .padding(.bottom, DS.Spacing.xl)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    leadingButton
                }
                ToolbarItem(placement: .principal) {
                    progressIndicator
                }
            }
        }
    }

    @ViewBuilder
    private var leadingButton: some View {
        if currentStep == .hero {
            YalaToolbarButton(systemName: "xmark", label: L10n.YalaAI.Onboarding.close) {
                onResult(.close)
            }
        } else {
            YalaToolbarButton(systemName: "chevron.left", label: L10n.YalaAI.Onboarding.back) {
                goBack()
            }
        }
    }

    private var progressIndicator: some View {
        HStack(spacing: DS.Spacing.sm) {
            ForEach(Step.allCases, id: \.rawValue) { step in
                Capsule()
                    .fill(step.rawValue <= currentStep.rawValue ? Color.electricIndigo : theme.secondaryText.opacity(0.2))
                    .frame(width: step == currentStep ? 24 : 8, height: 8)
                    .dsAnimation(.spring(response: 0.3), value: currentStep, reduceMotion: reduceMotion)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(L10n.YalaAI.Onboarding.progressLabel(currentStep.rawValue, Step.allCases.count))
    }

    // MARK: - Step content (switch transition)

    @ViewBuilder
    private var stepContent: some View {
        switch currentStep {
        case .hero:         heroStep
        case .capabilities: capabilitiesStep
        case .personalize:  personalizeStep
        case .consent:      consentStep
        }
    }

    // MARK: - Step 1: Hero

    private var heroStep: some View {
        VStack(spacing: DS.Spacing.lg) {
            Spacer(minLength: DS.Spacing.md)

            YalaAIChatPreview()
                .frame(maxHeight: 280)

            VStack(spacing: DS.Spacing.sm) {
                Text(L10n.YalaAI.Onboarding.step1Title)
                    .font(DS.Typography.largeTitle)
                    .foregroundStyle(.thPrimaryText)
                    .multilineTextAlignment(.center)

                Text(L10n.YalaAI.Onboarding.step1Subtitle)
                    .font(DS.Typography.body)
                    .foregroundStyle(.thSecondaryText)
                    .multilineTextAlignment(.center)
            }
            .accessibilityElement(children: .combine)
            .padding(.horizontal, DS.Spacing.md)

            Spacer(minLength: 0)
        }
    }

    // MARK: - Step 2: Capabilities

    private var capabilitiesStep: some View {
        VStack(spacing: DS.Spacing.xxl) {
            VStack(spacing: DS.Spacing.sm) {
                Text(L10n.YalaAI.Onboarding.step2Title)
                    .font(DS.Typography.largeTitle)
                    .foregroundStyle(.thPrimaryText)
                    .multilineTextAlignment(.center)

                Text(L10n.YalaAI.Onboarding.step2Subtitle)
                    .font(DS.Typography.body)
                    .foregroundStyle(.thSecondaryText)
                    .multilineTextAlignment(.center)
            }
            .padding(.top, DS.Spacing.xl)

            VStack(spacing: DS.Spacing.lg) {
                capabilityCard(
                    icon: "mic.fill",
                    iconColor: .hotPink,
                    title: L10n.YalaAI.Onboarding.step2Card1Title,
                    body: L10n.YalaAI.Onboarding.step2Card1Body,
                    badge: L10n.YalaAI.Onboarding.step2Card1Badge
                )
                capabilityCard(
                    icon: "bubble.left.and.bubble.right.fill",
                    iconColor: theme.accent,
                    title: L10n.YalaAI.Onboarding.step2Card2Title,
                    body: L10n.YalaAI.Onboarding.step2Card2Body,
                    badge: nil
                )
                capabilityCard(
                    icon: "lightbulb.fill",
                    iconColor: .essentialNeed,
                    title: L10n.YalaAI.Onboarding.step2Card3Title,
                    body: L10n.YalaAI.Onboarding.step2Card3Body,
                    badge: nil
                )
            }

            Spacer(minLength: 0)
        }
    }

    private func capabilityCard(icon: String, iconColor: Color, title: String, body: String, badge: String?) -> some View {
        HStack(alignment: .top, spacing: DS.Spacing.md) {
            ZStack {
                RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous)
                    .fill(iconColor.opacity(0.18))
                    .frame(width: 44, height: 44)
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .semibold)) // A11Y-DT: card icon
                    .foregroundStyle(iconColor)
            }

            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                HStack(spacing: DS.Spacing.sm) {
                    Text(title)
                        .font(DS.Typography.headline)
                        .foregroundStyle(.thPrimaryText)
                        // La misma tarjeta que la intro de Grupos, donde el título salía cortado a una línea.
                        .fixedSize(horizontal: false, vertical: true)
                    if let badge {
                        Text(badge)
                            .font(DS.Typography.captionSmall.weight(.semibold))
                            .padding(.horizontal, DS.Spacing.sm)
                            .padding(.vertical, DS.Spacing.xxs)
                            .background(Color.essentialNeed.opacity(0.22))
                            .foregroundStyle(Color.essentialNeed)
                            .clipShape(Capsule())
                    }
                }
                Text(body)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.thSecondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(DS.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .solidCard(padding: 0, radius: DS.Radius.lg)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title). \(body)")
    }

    // MARK: - Step 3: Hazla a tu manera (UX 2.2 · L14-3, variante 3)

    /// Tono y estilo en un solo paso, con lo elegido RELLENO y un único ejemplo que junta las dos elecciones. Es la
    /// misma vista que la hoja «Tono de Yala IA» del chat y de Ajustes (L14-10): lo que se elige aquí se cambia después
    /// viendo lo mismo.
    private var personalizeStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.Spacing.lg) {
                stepHeader(
                    title: L10n.UXL14.personalizeTitle,
                    subtitle: L10n.UXL14.personalizeSubtitle
                )
                .frame(maxWidth: .infinity)

                YalaAIPersonalizeForm()
            }
            .padding(.bottom, DS.Spacing.lg)
        }
        .scrollIndicators(.hidden)
    }

    // MARK: - Step 4: Antes de empezar (UX 2.2 · L14-2, variante 2)

    /// El permiso de datos, después de saber qué es Yala IA. Reparte en tres filas el mismo texto legal que decía el
    /// aviso (qué se envía, a quién y para qué), sin añadirle nada, y nombra el sitio real donde se apaga.
    private var consentStep: some View {
        ScrollView {
            VStack(spacing: DS.Spacing.xl) {
                stepHeader(
                    title: L10n.UXL14.consentTitle,
                    subtitle: L10n.UXL14.consentSubtitle
                )

                VStack(alignment: .leading, spacing: DS.Spacing.lg) {
                    consentRow(
                        icon: "doc.text.magnifyingglass",
                        fill: .selectedIndigoFill,
                        title: L10n.UXL14.consentReadsTitle,
                        body: L10n.UXL14.consentReadsBody
                    )
                    consentRow(
                        icon: "checkmark.shield.fill",
                        fill: .incomeFill,
                        title: L10n.UXL14.consentUseTitle,
                        body: L10n.UXL14.consentUseBody
                    )
                    // El texto del aviso «Yala IA con tu cuenta de Yala», entero y sin cambiar: es el mismo permiso.
                    if includesCloudExplore {
                        consentRow(
                            icon: "person.crop.circle.fill",
                            fill: .selectedIndigoFill,
                            title: L10n.AIConsent.cloudExploreTitle,
                            body: L10n.AIConsent.cloudExploreMessage
                        )
                        .accessibilityIdentifier("yala_ai_onboarding_consent_cloud")
                    }
                    consentRow(
                        icon: "hand.raised.fill",
                        fill: .emphasisPinkFill,
                        title: L10n.UXL14.consentDecideTitle,
                        body: includesCloudExplore
                            ? L10n.ArreglosFinde23.aiConsentDecideCloudBody(
                                path: "\(L10n.Profile.title) › \(L10n.Settings.aiPrivacy)",
                                row: L10n.AIPrivacy.cloudExploreRow)
                            : L10n.UXL14.consentDecideBody("\(L10n.Profile.title) › \(L10n.Settings.aiPrivacy)")
                    )
                }
                .padding(DS.Spacing.lg)
                .frame(maxWidth: .infinity, alignment: .leading)
                .solidCard(padding: 0, radius: DS.Radius.lg)
                .accessibilityIdentifier("yala_ai_onboarding_consent")

                Button {
                    openURL(AppConstants.privacyURL)
                } label: {
                    Text(L10n.AIConsent.privacyPolicy)
                        .font(DS.Typography.label)
                        .foregroundStyle(theme.accentText)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("yala_ai_onboarding_privacy")
            }
            .padding(.bottom, DS.Spacing.lg)
        }
        .scrollIndicators(.hidden)
    }

    private func consentRow(icon: String, fill: Color, title: String, body: String) -> some View {
        HStack(alignment: .top, spacing: DS.Spacing.md) {
            SolidIconTile(systemName: icon, fill: fill)
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(title)
                    .font(DS.Typography.headline)
                    .foregroundStyle(.thPrimaryText)
                Text(body)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.thSecondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Shared subviews

    private func stepHeader(title: String, subtitle: String) -> some View {
        VStack(spacing: DS.Spacing.sm) {
            Text(title)
                .font(DS.Typography.largeTitle)
                .foregroundStyle(.thPrimaryText)
                .multilineTextAlignment(.center)

            Text(subtitle)
                .font(DS.Typography.body)
                .foregroundStyle(.thSecondaryText)
                .multilineTextAlignment(.center)
        }
        .padding(.top, DS.Spacing.md)
    }

    // MARK: - CTA

    private var ctaSection: some View {
        let label = currentStep == .consent
            ? L10n.UXL14.consentCTA
            : L10n.YalaAI.Onboarding.continueAction

        return YalaPrimaryButton(label) {
            advance()
        }
        .accessibilityIdentifier(currentStep == .consent ? "yala_ai_onboarding_accept" : "yala_ai_onboarding_continue")
    }

    private func goBack() {
        guard let prev = Step(rawValue: currentStep.rawValue - 1) else { return }
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.3)) {
            currentStep = prev
        }
    }

    private func advance() {
        if let next = Step(rawValue: currentStep.rawValue + 1) {
            withAnimation(reduceMotion ? nil : .smooth(duration: 0.3)) {
                currentStep = next
            }
        } else {
            // «Aceptar y empezar»: el permiso se guarda aquí, con el mismo valor que guardaba el aviso. La presentación
            // vista la persiste el launcher al recibir `.complete`.
            appPreferences.aiChatConsentAccepted = true
            // Opción A: el mismo «Aceptar y empezar» da el permiso de la nube cuando la pantalla lo enseñó.
            if includesCloudExplore { YalaIACloudExploreConsentStore.write(.accepted) }
            onResult(.complete)
        }
    }
}

/// Qué permisos enseña «Antes de empezar». Pura, para los tests.
enum YalaIAOnboardingConsentScope {
    /// El de la nube va aquí solo si el camino existe y la persona aún no lo contestó.
    static func includesCloudExplore(available: Bool, consent: YalaIACloudExploreConsent?) -> Bool {
        YalaIAChatRouteLogic.needsCloudExploreConsentPrompt(available: available, consent: consent)
    }
}
