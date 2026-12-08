//
//  TutorialsListView.swift
//  Yala
//
//  Created by Yala.
//

import SwiftUI

struct TutorialsListView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.settingsListIsAlongside) private var settingsListIsAlongside
    /// Los tutoriales hechos, releídos cada vez que la lista aparece (UX 2.2 · L16-16). `Tutorial.isCompleted` lee
    /// `UserDefaults` y nadie observa ese cambio: al volver de terminar uno, el ✓ no salía hasta reabrir Ajustes.
    @State private var completed: Set<Tutorial> = []

    var body: some View {
        YalaSettingsList {
                // Header
                Section {
                    VStack(spacing: DS.Spacing.sm) {
                        Image(systemName: "book.fill")
                            .font(DS.Typography.amountLarge)
                            .foregroundStyle(.thAccentText)
                            .padding(.bottom, DS.Spacing.sm)

                        Text(L10n.Settings.tutorials)
                            .font(.title2.bold())
                            .foregroundStyle(.thPrimaryText)

                        Text(L10n.Tutorials.subtitle)
                            .font(DS.Typography.body)
                            .foregroundStyle(.thSecondaryText)
                            .multilineTextAlignment(.center)
                    }
                    // Aire lateral: la fila no lleva márgenes, y con el texto a punto de caber en una línea SwiftUI recorta los bordes
                    // de los glifos (medido 2026-10-03: Tutoriales en el SE en vertical, Personalización en el Pro Max girado).
                    .padding(.horizontal, DS.Spacing.sm)
                    .frame(maxWidth: .infinity)
                    .padding(.top, DS.Spacing.lg)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                    .listRowSeparator(.hidden)
                }

                // Las guías de Integraciones (2.4, parte 2), con Apple Pay: se hacen fuera de Yala, un paso por pantalla.
                integracionesSection

                // Sections
                ForEach(TutorialCategory.allCases) { category in
                    categorySection(category)
                }
            }
        .yalaScreenBackground(.subtle)
        .navigationTitle(L10n.Settings.tutorials)
        .navigationBarTitleDisplayMode(.inline)
        .swipeBack()
        .toolbar {
            // Con la lista de Ajustes al lado, la lista es la vuelta (UX 2.2 · L16-20).
            if !settingsListIsAlongside {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "chevron.left", label: L10n.Action.back) {
                        dismiss()
                    }
                }
            }
        }
        .onAppear { completed = Set(Tutorial.allCases.filter(\.isCompleted)) }
        .navigationDestination(for: Tutorial.self) { tutorial in
            // Apple Pay se hace fuera de Yala, en Atajos: es una guía por pasos (referencia del 2026-09-15), no el
            // carrusel de vídeo de los tutoriales que se hacen dentro de la app. Desde 2.4 vive en «Integraciones».
            if tutorial.usesStepGuide {
                IntegracionGuiaView(.applePay)
            } else {
                TutorialDetailView(tutorial: tutorial)
            }
        }
        .navigationDestination(for: IntegracionGuiaID.self) { guia in
            IntegracionGuiaView(guia)
        }
    }

    // MARK: - Category Section

    @ViewBuilder
    private func categorySection(_ category: TutorialCategory) -> some View {
        YalaSettingsSection(category.title) {
            // En una `List`, el `NavigationLink` pinta su propio chevron: la fila ya no lleva el suyo.
            // Apple Pay sale en «Integraciones», arriba: aquí estaría dos veces.
            ForEach(category.tutorials.filter { !$0.usesStepGuide }) { tutorial in
                NavigationLink(value: tutorial) {
                    tutorialRow(tutorial)
                }
                .accessibilityIdentifier("tutorial_row_\(tutorial.rawValue)")
                .accessibilityValue(completed.contains(tutorial) ? L10n.UXL15.tutorialDone : "")
            }
        }
    }

    // MARK: - Integraciones

    private var integracionesSection: some View {
        YalaSettingsSection(L10n.IntegracionesGuias24.tutorialsSection) {
            ForEach(IntegracionGuiaID.allCases) { guia in
                NavigationLink(value: guia) {
                    HStack(spacing: DS.Spacing.md) {
                        Image(systemName: Self.icono(guia))
                            .font(DS.Typography.subheadline).fontWeight(.medium)
                            .foregroundStyle(.white)
                            .frame(width: 28, height: 28)
                            .background(RoundedRectangle(cornerRadius: 6).fill(Self.color(guia)))
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                            Text(L10n.IntegracionesGuias24.guideTitle(guia))
                                .font(DS.Typography.bodyBold)
                                .foregroundStyle(.thPrimaryText)
                            Text(L10n.IntegracionesGuias24.stepsCount(IntegracionGuiaCatalogo.pasos(guia).count))
                                .font(DS.Typography.labelSmall)
                                .foregroundStyle(.thSecondaryText)
                        }
                        Spacer()
                    }
                    .contentShape(Rectangle())
                }
                .accessibilityIdentifier("tutorial_row_guia_\(guia.rawValue)")
            }
        }
    }

    /// El icono y el color de la fila de cada integración en Ajustes › Integraciones (`IntegracionKind`).
    private static func icono(_ guia: IntegracionGuiaID) -> String { kind(guia).icono }
    private static func color(_ guia: IntegracionGuiaID) -> Color { kind(guia).color }
    private static func kind(_ guia: IntegracionGuiaID) -> IntegracionKind { guia.kind(ia: .claude) }

    // MARK: - Tutorial Row

    @ViewBuilder
    private func tutorialRow(_ tutorial: Tutorial) -> some View {
        HStack(spacing: DS.Spacing.md) {
            Image(systemName: tutorial.icon)
                .font(DS.Typography.subheadline).fontWeight(.medium)
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(tutorial.color)
                )

            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(tutorial.title)
                    .font(DS.Typography.bodyBold)
                    .foregroundStyle(.thPrimaryText)

                Text(String(format: L10n.Tutorials.stepsCount, tutorial.steps.count))
                    .font(DS.Typography.labelSmall)
                    .foregroundStyle(.thSecondaryText)
            }

            Spacer()

            if completed.contains(tutorial) {
                Image(systemName: "checkmark.circle.fill")
                    .font(DS.Typography.body)
                    .foregroundStyle(.thAccentText)
                    .accessibilityHidden(true)
            }
        }
        .contentShape(Rectangle())
    }
}
