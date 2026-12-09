//
//  Tutorial24CorreoNoLlegaView.swift
//  Yala
//
//  El tutorial del correo, a los 2 días de terminar sus pasos sin que llegue ningún aviso (criterio 3 del ticket):
//  «Pasaron 2 días y no llegó nada», las tres causas habituales y la confirmación de Gmail. Desde el 24-nov-2026 Gmail
//  manda un enlace, no un código: se enseña lo que haya llegado con la misma regla de la guía de Integraciones
//  (`GmailConfirmationStepLogic.offer`): el enlace, el código con «Copiar código» si un correo viejo lo trae, o buscarlo.
//  El tutorial sigue abierto: no se marca hecho hasta que llegue el primer aviso.
//

import SwiftUI

struct Tutorial24CorreoNoLlegaView: View {
    let alVolverALaGuia: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.yalaTheme) private var theme
    @State private var correo = BankEmailModel()
    @State private var copiado = false
    @State private var muestraProblemas = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.Spacing.lg) {
                Text(L10n.Tutoriales24.mailTitle)
                    .font(DS.Typography.title2)
                    .foregroundStyle(.thPrimaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("tutorial24_mail_nothing")
                Text(L10n.Tutoriales24.mailIntro)
                    .font(DS.Typography.body)
                    .foregroundStyle(.thSecondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                VStack(alignment: .leading, spacing: DS.Spacing.md) {
                    ForEach(1...3, id: \.self) { causa in
                        HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.sm) {
                            Text("\(causa).")
                                .font(DS.Typography.bodyBold)
                                .foregroundStyle(.thAccentText)
                                .monospacedDigit()
                            Text(L10n.Tutoriales24.mailCause(causa))
                                .font(DS.Typography.body)
                                .foregroundStyle(.thPrimaryText)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("tutorial24_mail_cause_\(causa)")
                    }
                }
                .padding(DS.Spacing.lg)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous))
                Text(L10n.Tutoriales24.mailGmailHeader)
                    .font(DS.Typography.caption.weight(.semibold))
                    .foregroundStyle(.thSecondaryText)
                    .textCase(.uppercase)
                    .accessibilityAddTraits(.isHeader)
                confirmacionDeGmail
                Text(L10n.Tutoriales24.mailStillOpen)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.thSecondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                Tutorial24BotonProblemas { muestraProblemas = true }
            }
            .padding(DS.Spacing.lg)
            .frame(maxWidth: DS.Adaptive.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaBar(edge: .bottom) { botones }
        .yalaScreenBackground(.subtle)
        .navigationTitle(L10n.Tutoriales24.rowTitle(.correo))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $muestraProblemas) { Tutorial24ProblemasSheet(tutorial: .correo) }
        .task { if correo.info == nil { await correo.refresh() } }
    }

    @ViewBuilder
    private var confirmacionDeGmail: some View {
        let textos = L10n.IntegracionesGuias24.self
        switch GmailConfirmationStepLogic.offer(for: correo.info) {
        case .link(let url):
            YalaSecondaryButton(textos.confirmLink, icon: "arrow.up.forward.app") { openURL(url) }
                .accessibilityIdentifier("tutorial24_mail_gmail_link")
        case .code(let codigo):
            YalaSecondaryButton(copiado ? textos.copied : textos.confirmCode(codigo), icon: "doc.on.doc") {
                UIPasteboard.general.string = codigo
                copiado = true
                DS.Haptic.success()
            }
            .accessibilityIdentifier("tutorial24_mail_gmail_code")
        case .alreadyWorking:
            Label(textos.confirmDone, systemImage: "checkmark.circle.fill")
                .font(DS.Typography.bodyBold)
                .foregroundStyle(.thAccentText)
        case .search:
            YalaSecondaryButton(correo.gmailSearch.isSearching ? textos.confirmSearching : textos.confirmSearch,
                                icon: "arrow.clockwise", isDisabled: !correo.gmailSearch.canSearchByHand) {
                Task { await correo.searchGmailConfirmationByHand() }
            }
            .accessibilityIdentifier("tutorial24_mail_gmail_search")
        }
    }

    private var botones: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: DS.Spacing.md) { esperar; volverALaGuia }
            VStack(spacing: DS.Spacing.sm) { volverALaGuia; esperar }
        }
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.vertical, DS.Spacing.sm)
        .frame(maxWidth: DS.Adaptive.readableWidth)
        .frame(maxWidth: .infinity)
    }

    private var volverALaGuia: some View {
        YalaPrimaryButton(L10n.Tutoriales24.mailBackToGuide, action: alVolverALaGuia)
            .accessibilityIdentifier("tutorial24_mail_back_to_guide")
    }

    private var esperar: some View {
        YalaSecondaryButton(L10n.Tutoriales24.mailKeepWaiting) { dismiss() }
            .accessibilityIdentifier("tutorial24_mail_keep_waiting")
    }
}

/// «¿Tienes problemas?» de un tutorial: la página de la web (`Tutorial24Web`) y «Escribirle a Yala». La misma hoja, con
/// los mismos textos y botones, que la de las guías de Integraciones (`IntegracionProblemasSheet`).
struct Tutorial24ProblemasSheet: View {
    let tutorial: Tutorial24

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var muestraFormulario = false
    @State private var detent: PresentationDetent = .medium

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.Spacing.lg) {
                    Text(L10n.Tutoriales24.problemsBody)
                        .font(DS.Typography.body)
                        .foregroundStyle(.thSecondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                    VStack(spacing: DS.Spacing.sm) {
                        if let pagina = Tutorial24Web.pagina(tutorial) {
                            YalaPrimaryButton(L10n.Integraciones24.problemsWeb) { openURL(pagina) }
                                .accessibilityIdentifier("tutorial24_problems_web")
                        }
                        YalaSecondaryButton(L10n.Integraciones24.problemsWrite) { muestraFormulario = true }
                            .accessibilityIdentifier("tutorial24_problems_write")
                    }
                }
                .padding(DS.Spacing.lg)
            }
            .scrollBounceBehavior(.basedOnSize)
            .navigationTitle(L10n.Integraciones24.problems)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    YalaToolbarTextButton(L10n.Integraciones24.problemsClose) { dismiss() }
                        .accessibilityIdentifier("tutorial24_problems_close")
                }
            }
            .yalaScreenBackground(detent == .large ? .subtle : .transparent)
        }
        .presentationDetents([.medium, .large], selection: $detent)
        .sheet(isPresented: $muestraFormulario) {
            SupportFormSheet()
        }
        .accessibilityIdentifier("tutorial24_problems_sheet")
    }
}
