//
//  InvitarPorCorreoView.swift
//  Yala
//
//  «Invitar por correo» (YAL-40, opción B de la maqueta): escribes uno o varios correos y Yala les manda el enlace.
//

import SwiftUI

struct InvitarPorCorreoView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.yalaTheme) private var theme
    @Bindable var model: InvitarPorCorreoModel
    /// Cierra esta hoja y comparte el enlace de siempre.
    let onCompartirEnlace: () -> Void

    @State private var selectedDetent: PresentationDetent = .medium
    @FocusState private var escribiendo: Bool

    private var sinRed: Bool { !NetworkMonitor.shared.isConnected }
    private var aviso: String? { sinRed ? L10n.InvitarPorCorreo.sinRed : model.aviso }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.Spacing.lg) {
                    Text(L10n.InvitarPorCorreo.mensaje)
                        .font(DS.Typography.body)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    campo

                    if !model.correos.isEmpty {
                        FlowLayout(spacing: DS.Spacing.sm) {
                            ForEach(model.correos, id: \.self) { chip($0) }
                        }
                    }

                    if let aviso {
                        Label(aviso, systemImage: sinRed ? "wifi.slash" : "exclamationmark.circle")
                            .font(DS.Typography.label)
                            .foregroundStyle(.primary)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityElement(children: .combine)
                            .accessibilityIdentifier("invite_email_notice")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(DS.Spacing.lg)
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaBar(edge: .bottom) { pie }
            .yalaScreenBackground(selectedDetent == .large ? .subtle : .transparent)
            .navigationTitle(L10n.InvitarPorCorreo.titulo)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "xmark", label: L10n.Action.close) { dismiss() }
                        .accessibilityIdentifier("invite_email_close")
                }
            }
        }
        .yalaSheetDetents([.medium, .large], selection: $selectedDetent)
        .presentationDragIndicator(.visible)
        .onChange(of: aviso) { _, nuevo in
            if let nuevo { AccessibilityNotification.Announcement(nuevo).post() }
        }
    }

    private var campo: some View {
        HStack(spacing: DS.Spacing.sm) {
            TextField(L10n.InvitarPorCorreo.campo, text: $model.texto)
                .textContentType(.emailAddress)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .focused($escribiendo)
                .onSubmit {
                    guard !model.texto.isEmpty else { return }
                    model.anadirLoEscrito()
                    escribiendo = true
                }
                .onChange(of: model.texto) { model.alEscribir() }
                .accessibilityIdentifier("invite_email_field")
            if !model.texto.isEmpty {
                Button(L10n.InvitarPorCorreo.anadir) { model.anadirLoEscrito() }
                    .font(DS.Typography.label)
                    .foregroundStyle(theme.accentText)
                    .accessibilityIdentifier("invite_email_add")
            }
        }
        .font(DS.Typography.body)
        .padding(DS.Spacing.md)
        .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.card, style: .continuous))
        .disabled(model.enviando)
    }

    private func chip(_ correo: String) -> some View {
        Button {
            DS.Haptic.selection()
            model.quitar(correo)
        } label: {
            HStack(spacing: DS.Spacing.xs) {
                Text(correo)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Image(systemName: "xmark")
                    .font(DS.Typography.captionSmall)
                    .foregroundStyle(.secondary)
            }
            .font(DS.Typography.label)
            .foregroundStyle(.primary)
            .frame(maxWidth: 280)
            .fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, DS.Spacing.md)
            .padding(.vertical, DS.Spacing.sm)
            .background(.thCard, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(model.enviando)
        .accessibilityLabel(L10n.InvitarPorCorreo.quitar(correo))
        .accessibilityIdentifier("invite_email_chip_\(correo)")
    }

    private var pie: some View {
        VStack(spacing: DS.Spacing.sm) {
            YalaPrimaryButton(
                L10n.InvitarPorCorreo.enviar,
                isDisabled: sinRed || !model.hayAlgoQueEnviar,
                isLoading: model.enviando,
                disabledHint: sinRed ? L10n.InvitarPorCorreo.sinRed : nil
            ) {
                Task {
                    if await model.enviarLista() {
                        DS.Haptic.success()
                        dismiss()
                    } else {
                        DS.Haptic.error()
                    }
                }
            }
            .accessibilityIdentifier("invite_email_send")
            Button(L10n.InvitarPorCorreo.compartirEnlace) { onCompartirEnlace() }
                .font(DS.Typography.label)
                .foregroundStyle(theme.accentText)
                .padding(.vertical, DS.Spacing.xs)
                .disabled(model.enviando)
                .accessibilityIdentifier("invite_email_share_link")
        }
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.bottom, DS.Spacing.sm)
    }
}
