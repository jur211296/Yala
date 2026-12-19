//
//  FABStackView.swift
//  Yala
//
//  El «+» de Panel, Estadísticas y Registros (`BotonMas`: un toque abre la hoja con Manual, Voz, Imagen y Yala IA;
//  mantenerlo abre el abanico). Sin cuenta o sin categorías, la salida a lo que falta. Lo usan PanelView,
//  DetailContainerView y RecordsStandaloneView.
//

import SwiftUI

struct FABStackView: View {

    // MARK: - Configuration

    let canUseVoiceInput: Bool
    let isVoiceLocked: Bool
    let isImageLocked: Bool
    let isChatLocked: Bool
    /// Yala IA entre las opciones (Ajustes puede quitarlo).
    let chatFABVisible: Bool
    /// Qué falta para registrar cuando `canUseVoiceInput` es `false` (card 7jfp). Sin cuenta o sin categorías, el botón
    /// dice qué falta y lleva a la salida —el mismo botón rosa de la fila del Panel— en vez del «+» gris y mudo.
    var missingStep: PanelQuickActionsGateLogic.State = .ready
    /// «Crea tu primera cuenta» o «Crear categorías» del botón; lo resuelve quien lo monta, como en su fila.
    var onResolveMissingStep: () -> Void = {}

    // MARK: - Callbacks

    let onVoiceTap: () -> Void
    let onImageTap: () -> Void
    let onManualTap: () -> Void
    let onUpgradeVoice: () -> Void
    let onUpgradeImage: () -> Void
    let onChatTap: () -> Void
    let onUpgradeChat: () -> Void

    // MARK: - Internal State

    @State private var showAIConsentAlert = false
    @State private var pendingAIInput: PendingAIInput = .voice

    // MARK: - Environment

    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.yalaTheme) private var theme

    // MARK: - Body

    var body: some View {
        cuerpoFlotante
            // Quien lo monta lo pone a pantalla completa: el «+» va abajo a la derecha y el oscurecido del abanico tapa
            // la página entera.
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
    }

    @ViewBuilder private var cuerpoFlotante: some View {
        if canUseVoiceInput {
            BotonMas(
                titulo: L10n.Transaction.new,
                opciones: opciones,
                idBoton: "fab_new_transaction",
                anclaGuia: "fab",
                // Abrirlo es empezar el siguiente registro: el aviso de «Guardado» se va, como al abrir otro formulario
                // (`SavedRecordNotice`).
                alAbrir: { DraftDiscardUndoNotice.hide(noticeIdentifier: SavedRecordNotice.noticeIdentifier) },
                elegir: elegir
            )
            .aiConsentAlert(isPresented: $showAIConsentAlert, pendingInput: $pendingAIInput) { input in
                switch input {
                case .voice: onVoiceTap()
                case .image: onImageTap()
                }
            }
        } else if missingStep != .ready {
            missingStepFAB
        } else {
            disabledFAB(background: DS.Semantic.disabledForeground.opacity(0.5))
        }
    }

    // MARK: - Opciones

    /// Manual, Voz, Imagen y Yala IA, en ese orden en la hoja y en el abanico. Yala IA sale solo si la persona no lo
    /// apagó en Ajustes (`chatFABVisible`); con la mascota encendida es la Gota, y la Gota viva se sienta sobre el «+»
    /// para abrirlo de un toque (`esYalaIA`, card YAL-620): sin la opción, tampoco hay Gota.
    private var opciones: [BotonMasOpcion] {
        var lista = [
            BotonMasOpcion(id: "fab_manual", icono: "square.and.pencil", texto: L10n.Panel.fabManual,
                           relleno: .electricIndigo),
            BotonMasOpcion(id: "fab_voice", icono: "waveform", texto: L10n.Panel.fabVoice, relleno: .hotPink,
                           conCandado: isVoiceLocked),
            BotonMasOpcion(id: "fab_image", icono: "camera.fill", texto: L10n.Panel.fabImage, relleno: .teal,
                           conCandado: isImageLocked)
        ]
        if chatFABVisible {
            lista.append(BotonMasOpcion(id: "fab_chat", icono: "sparkles", texto: L10n.Chat.assistantName,
                                        relleno: .proGoldOnCard, iconoColor: .black.opacity(0.78),
                                        conCandado: isChatLocked, esYalaIA: true))
        }
        return lista
    }

    private func elegir(_ id: String) {
        switch id {
        case "fab_voice":
            if isVoiceLocked {
                onUpgradeVoice()
            } else if !appPreferences.hasCurrentAIDataConsent {
                pendingAIInput = .voice
                showAIConsentAlert = true
            } else {
                onVoiceTap()
            }
        case "fab_image":
            if isImageLocked {
                onUpgradeImage()
            } else if !appPreferences.hasCurrentAIDataConsent {
                pendingAIInput = .image
                showAIConsentAlert = true
            } else {
                onImageTap()
            }
        case "fab_chat":
            // Sin Pro, el paywall. Con Pro, quien monta el botón decide entre la presentación (que pide el permiso en su
            // último paso, UX 2.2 · L14-2), el aviso de permiso y el chat (`YalaAIOnboardingLogic`): aquí solo se entra.
            if isChatLocked {
                onUpgradeChat()
            } else {
                onChatTap()
            }
        default:
            onManualTap()
        }
    }

    // MARK: - Lo que falta (card 7jfp)

    /// Sin cuenta o sin categorías: la salida, flotando, con el acabado de la fila del Panel (relleno rosa de marca,
    /// `emphasisPinkFill`, AA con blanco; sin degradado ni brillo). La línea de explicación de la fila va como pista de
    /// VoiceOver: flotando taparía el contenido.
    private var missingStepFAB: some View {
        let needsAccount = missingStep == .needsAccount
        let title = needsAccount ? L10n.Panel.createFirstAccount : L10n.Empty.activateCategoriesAction
        let hint = needsAccount ? L10n.Panel.createFirstAccountHint : L10n.Panel.createCategoriesHint
        return Button {
            DS.Haptic.selection()
            onResolveMissingStep()
        } label: {
            HStack(spacing: DS.Spacing.sm) {
                Image(systemName: needsAccount ? "creditcard.fill" : "tag.fill")
                    .font(DS.Typography.label)
                    .accessibilityHidden(true)
                Text(title)
                    .font(DS.Typography.label)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(Color.white)
            .padding(.horizontal, DS.Spacing.lg)
            .frame(minHeight: DS.Button.fabSize)
            .background(Capsule().fill(Color.emphasisPinkFill))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .dsFloatingShadow()
        .coachMarkAnchor("fab")
        .padding(.trailing, DS.Spacing.xl)
        .padding(.bottom, DS.Spacing.xxl)
        .accessibilityHint(hint)
        .accessibilityIdentifier(needsAccount ? "fab_create_first_account" : "fab_create_categories")
    }

    // MARK: - Disabled FAB

    private func disabledFAB(background: Color) -> some View {
        Button {} label: {
            Image(systemName: "plus")
                .font(DS.Typography.title)
                .foregroundStyle(theme.onAccent)
                .frame(width: DS.Button.fabSize, height: DS.Button.fabSize)
                .background(background)
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive())
        .dsFloatingShadow()
        .coachMarkAnchor("fab")
        .padding(.trailing, DS.Spacing.xl)
        .padding(.bottom, DS.Spacing.xxl)
        .disabled(true)
        .accessibilityLabel(L10n.Accessibility.newRecord)
        .accessibilityHint(L10n.Accessibility.createAccountFirst)
    }
}
