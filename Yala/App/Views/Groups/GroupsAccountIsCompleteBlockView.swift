//
//  GroupsAccountIsCompleteBlockView.swift
//  Yala
//
//  **Bloque [I]** · el bloqueo de la fila 4 de la tabla del ADR 2026-09-09 §7: hay una sesión privada
//  viva en este dispositivo y la cuenta que acaba de firmar lleva **Yala completo**.
//
//  POR QUÉ SE BLOQUEA Y NO SE RESUELVE. Aceptarla sería juntar dos datasets personales —el privado de
//  este móvil y el que esa cuenta ya tiene en la nube— y esa fusión no existe en el modelo: el ADR la
//  descartó explícitamente («se descartó migrar una sesión privada sobre una cuenta en la nube que ya
//  tiene datos porque sería una fusión de dos datasets personales, que no existe y no conviene
//  construir»). Lo único honesto es pararlo y contar por qué.
//
//  LO QUE ESTA PANTALLA NO HACE, Y ES EL CRITERIO DE ACEPTACIÓN: **ninguna escritura**. Ni el latch de
//  historial de Grupos, ni el desarme del boot-wipe, ni el registro del consent. Los arma el closure de
//  éxito de `GroupsBackendInviteModifier`, que corta antes de llegar a ellos.
//
//  LA SEGUNDA SALIDA es un botón desde L24b · YAL-72 (antes, solo texto: no había intent de router que
//  llegara a «Dónde viven tus datos»). Lo pide `RouterIntent.presentStorageSettings`, que drena
//  `ContentView` con su hoja de Ajustes abierta en esa fila, y usa el mismo estilo que «Usar otra cuenta».
//  **Solo sale si Ajustes ofrece la tarjeta de la nube** (`offersStorageSettingsExit`): sin App Attest o con
//  el kill puesto, mandar ahí sería la misma promesa rota con otro envoltorio. Sin ella, ni botón ni frase.
//

import SwiftUI

struct GroupsAccountIsCompleteBlockView: View {
    /// Soltar la cuenta rechazada y volver a ofrecer el sign-in.
    var onUseAnotherAccount: () -> Void
    /// Cerrar sin hacer nada. El recorrido se detuvo a propósito.
    var onDismiss: () -> Void
    /// La segunda salida: ir a «Dónde viven tus datos». `nil` cuando Ajustes no ofrece la tarjeta de la nube.
    var onOpenStorageSettings: (() -> Void)? = nil

    /// ¿Ofrece Ajustes la tarjeta de la nube en «Dónde viven tus datos»? La misma puerta y con las mismas entradas que
    /// `StorageSettingsView.offersCloudMigrationEntry`: si allí no hay nada que decidir, aquí no se manda a nadie.
    @MainActor static var offersStorageSettingsExit: Bool {
        StorageRowGateLogic.offersCloudMigrationEntry(
            remoteEnabled: CloudRemoteFlags.cloudModeEnabled,
            isEngaged: StorageRowGateLogic.isEngaged(
                persistedMode: StorageModePersistence.read(),
                uiState: CloudMigrationController.shared?.uiState ?? .idle),
            isAttestSupported: UITestHooks.fakeAttestSupport || AppAttestClient.canObtainSessionToken)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: DS.Spacing.xl) {
                    Spacer(minLength: DS.Spacing.xxl)

                    Image(systemName: "person.crop.circle.badge.exclamationmark")
                        .font(.system(size: 52)) // A11Y-DT: icono decorativo hero, tamaño fijo intencional (patrón GroupsSignInView)
                        .foregroundStyle(DS.Semantic.warningForeground)
                        .accessibilityHidden(true)

                    VStack(spacing: DS.Spacing.sm) {
                        Text(L10n.Groups.AccountIsComplete.title)
                            .font(DS.Typography.title2)
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.center)
                        Text(L10n.Groups.AccountIsComplete.body)
                            .font(DS.Typography.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, DS.Spacing.lg)
                    }

                    VStack(spacing: DS.Spacing.md) {
                        YalaPrimaryButton(L10n.Groups.AccountIsComplete.useAnotherAccount) {
                            DS.Haptic.selection()
                            onUseAnotherAccount()
                        }
                        .accessibilityIdentifier("groups_account_complete_use_another")

                        Button(L10n.Common.understood) {
                            onDismiss()
                        }
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("groups_account_complete_dismiss")
                    }
                    .padding(.horizontal, DS.Spacing.xl)

                    // La otra salida del ADR: dónde se decide usar esa cuenta como tu Yala. Con el mismo estilo que
                    // «Usar otra cuenta» (L24b · YAL-72), y solo si allí hay algo que decidir.
                    if let onOpenStorageSettings {
                        VStack(spacing: DS.Spacing.md) {
                            Text(L10n.Groups.AccountIsComplete.settingsHint)
                                .font(DS.Typography.caption)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)

                            YalaPrimaryButton(L10n.Storage.title) {
                                DS.Haptic.selection()
                                onOpenStorageSettings()
                            }
                            .accessibilityIdentifier("groups_account_complete_open_storage")
                        }
                        .padding(.horizontal, DS.Spacing.xl)
                    }

                    Spacer(minLength: DS.Spacing.xxl)
                }
                .padding(.vertical, DS.Spacing.xxl)
            }
            .yalaScreenBackground(.subtle)
            .navigationTitle(L10n.Groups.AccountIsComplete.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarTextButton(L10n.Action.close) { onDismiss() }
                        .accessibilityIdentifier("groups_account_complete_close")
                }
            }
        }
        .accessibilityIdentifier("groups_account_complete_block")
    }
}
