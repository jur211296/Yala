//
//  IntegracionGuiaPasoView.swift
//  Yala
//
//  Un paso de una guía de Integraciones (2.4, parte 2): en qué app se hace, el dibujo, el nombre exacto de lo que se toca,
//  lo que se elige (la app, el correo, la IA) y lo que Yala deja listo (abrir la app, copiar, mandarse el enlace). Abajo,
//  «¿Tienes problemas?». Los botones de «Atrás» y «Siguiente» son del contenedor (`IntegracionGuiaView`).
//

import SwiftUI

struct IntegracionGuiaPasoView: View {
    let guia: IntegracionGuiaID
    let paso: IntegracionGuiaPaso
    @Binding var eleccion: IntegracionGuiaEleccionHecha
    let sistema: BankNoticeGuideVersion
    /// La dirección de correo de Yala y la búsqueda de Gmail: del contenedor, para no pedirla en cada paso.
    let correo: BankEmailModel
    let alTenerProblemas: () -> Void

    @Environment(\.openURL) private var openURL
    @Environment(\.yalaTheme) private var theme
    @Environment(AppPreferences.self) private var appPreferences

    @State private var copiado: IntegracionGuiaFacilidad?
    @State private var gmailCuenta = BankEmailGmailAccount.stored() ?? ""

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.lg) {
            enLaApp
            IntegracionGuiaDibujoView(dibujo: paso.dibujo, app: paso.app)
                .frame(maxWidth: .infinity)
            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                Text(L10n.IntegracionesGuias24.titulo(paso, eleccion: eleccion))
                    .font(DS.Typography.title2)
                    .foregroundStyle(.thPrimaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("integracion_guia_title")
                Text(L10n.IntegracionesGuias24.cuerpo(paso, eleccion: eleccion, sistema: sistema))
                    .font(DS.Typography.body)
                    .foregroundStyle(.thSecondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("integracion_guia_body")
            }
            if let tipo = paso.eleccion { elegir(tipo) }
            if paso.facilidad == .copiarDireccionCorreo || (paso.facilidad == .abrirCorreo && eleccion.correo == .gmail) {
                datosDelCorreo
            }
            if let facilidad = paso.facilidad { boton(facilidad) }
            if paso.id == "correos.gmail.reenvio" { avisoReenviaTodo }
            Button(action: alTenerProblemas) {
                Text(L10n.IntegracionesGuias24.problems)
                    .font(DS.Typography.subheadline)
                    .underline()
                    .foregroundStyle(.thPrimaryText)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("integracion_guia_problems")
        }
        .task(id: paso.id) { await alAparecer() }
    }

    // MARK: - En qué app

    private var enLaApp: some View {
        HStack(spacing: DS.Spacing.xs) {
            Circle()
                .fill(IntegracionGuiaDibujoView.color(paso.app, acento: theme.accent))
                .frame(width: 8, height: 8)
                .accessibilityHidden(true)
            Text(L10n.IntegracionesGuias24.inApp(L10n.IntegracionesGuias24.appName(paso.app)))
                .font(DS.Typography.labelSmall.weight(.semibold))
                .foregroundStyle(.thSecondaryText)
        }
        .padding(.horizontal, DS.Spacing.sm)
        .padding(.vertical, DS.Spacing.xs)
        .background(.thCard, in: Capsule())
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("integracion_guia_app")
    }

    // MARK: - Elegir

    @ViewBuilder
    private func elegir(_ tipo: IntegracionGuiaEleccion) -> some View {
        switch tipo {
        case .app:
            let apps = IntegracionGuiaCatalogo.appsOfrecidas(
                regionCode: Locale.current.region?.identifier, mainCurrencyCode: appPreferences.defaultCurrencyCode.rawValue)
            chips(apps.map { ($0.rawValue, L10n.IntegracionesGuias24.noticeAppChoice($0), $0 == .other ? "plus" : "bell.badge") },
                  elegida: apps.contains(eleccion.app) ? eleccion.app.rawValue : apps.first?.rawValue) { raw in
                if let app = BankNoticeBank(rawValue: raw) { eleccion.app = app }
            }
            .onAppear {
                if !apps.contains(eleccion.app), let primera = apps.first { eleccion.app = primera }
            }
        case .correo:
            chips(BankEmailProvider.allCases.map { ($0.rawValue, $0.name, "envelope") }, elegida: eleccion.correo.rawValue) { raw in
                if let correo = BankEmailProvider(rawValue: raw) { eleccion.correo = correo }
            }
        case .ia:
            chips(ConectaTuIALogic.Provider.allCases.map { ($0.rawValue, $0.displayName, "sparkles") },
                  elegida: eleccion.ia.rawValue) { raw in
                if let ia = ConectaTuIALogic.Provider(rawValue: raw) { eleccion.ia = ia }
            }
        }
    }

    private func chips(
        _ opciones: [(id: String, texto: String, icono: String)], elegida: String?, alElegir: @escaping (String) -> Void
    ) -> some View {
        FlowLayout(spacing: DS.Spacing.sm) {
            ForEach(opciones, id: \.id) { opcion in
                SelectionChip(icon: opcion.icono, text: opcion.texto, isSelected: opcion.id == elegida) {
                    alElegir(opcion.id)
                }
                .frame(minHeight: 44)
                .accessibilityAddTraits(opcion.id == elegida ? .isSelected : [])
                .accessibilityIdentifier("integracion_guia_choice_\(opcion.id)")
            }
        }
    }

    // MARK: - El correo

    /// La dirección de Yala (paso de copiarla) o el Gmail de la persona (paso de abrir el reenvío de su cuenta).
    @ViewBuilder
    private var datosDelCorreo: some View {
        if paso.facilidad == .abrirCorreo {
            TextField(L10n.IntegracionesGuias24.gmailAccount, text: $gmailCuenta)
                .textContentType(.emailAddress)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .padding(DS.Spacing.md)
                .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous))
                .onSubmit { guardarGmail() }
                .onChange(of: gmailCuenta) { _, _ in guardarGmail() }
                .accessibilityIdentifier("integracion_guia_gmail_account")
        } else if !correosTieneCuenta {
            aviso(L10n.IntegracionesGuias24.needsAccount, id: "integracion_guia_needs_account")
        } else {
            switch correo.phase {
            case .loading:
                HStack(spacing: DS.Spacing.sm) {
                    ProgressView()
                    Text(L10n.IntegracionesGuias24.addressLoading)
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.thSecondaryText)
                }
                .accessibilityElement(children: .combine)
            case .failed:
                VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                    aviso(L10n.IntegracionesGuias24.addressFailed, id: "integracion_guia_address_failed")
                    Button(L10n.IntegracionesGuias24.retry) { Task { await correo.refresh() } }
                        .font(DS.Typography.bodyBold)
                        .foregroundStyle(.thAccentText)
                        .frame(minHeight: 44)
                }
            case .ready(let info):
                direccion(info.address)
            }
        }
    }

    private func direccion(_ texto: String) -> some View {
        Text(texto)
            .font(DS.Typography.body.monospaced())
            .foregroundStyle(.thPrimaryText)
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(DS.Spacing.md)
            .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous))
            .accessibilityIdentifier("integracion_guia_address")
    }

    private func aviso(_ texto: String, id: String) -> some View {
        Text(texto)
            .font(DS.Typography.subheadline)
            .foregroundStyle(.thPrimaryText)
            .fixedSize(horizontal: false, vertical: true)
            .padding(DS.Spacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous))
            .accessibilityIdentifier(id)
    }

    /// Card «Reenvío desde Gmail» (2.3.1): «Reenviar una copia del correo entrante» manda TODO el correo a Yala.
    private var avisoReenviaTodo: some View {
        Label {
            Text(L10n.IntegracionesGuias24.gmailForwardsEverything)
                .font(DS.Typography.caption.weight(.semibold))
                .foregroundStyle(.thPrimaryText)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(DS.Typography.caption)
                .foregroundStyle(DS.Semantic.warningForeground)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("bank_email_gmail_forwards_everything")
    }

    /// Lo que la guía pinta según la cuenta de Yala (las reglas de la parte 1, `IntegracionesCuenta`), atado a la sesión
    /// para repintar si se inicia o se cierra con la guía abierta (`CloudSessionRevisionWiringTests`).
    private var correosTieneCuenta: Bool {
        CloudSessionRevision.shared.track()
        return UITestHooks.bankEmailFake || IntegracionesCuenta.correos()
    }

    private var iaTieneCuenta: Bool {
        CloudSessionRevision.shared.track()
        return IntegracionesCuenta.ia()
    }

    private var direccionIA: String {
        #if DEV_BUILD
        ConectaTuIALogic.connectorAddress(isDevBuild: true)
        #else
        ConectaTuIALogic.connectorAddress(isDevBuild: false)
        #endif
    }

    // MARK: - Lo que Yala deja listo

    @ViewBuilder
    private func boton(_ facilidad: IntegracionGuiaFacilidad) -> some View {
        let textos = L10n.IntegracionesGuias24.self
        switch facilidad {
        case .abrirAtajos:
            botonDeAyuda(textos.openShortcuts, detalle: textos.openShortcutsDetail, icono: "arrow.up.forward.app",
                         id: facilidad) { abrir("shortcuts://") }
        case .copiarYala:
            botonDeAyuda(copiado == facilidad ? textos.copied : textos.copyYala, detalle: textos.copyYalaDetail,
                         icono: copiado == facilidad ? "checkmark" : "doc.on.doc", id: facilidad) { copiar("Yala", facilidad) }
        case .copiarDireccionCorreo:
            if let direccion = correo.info?.address {
                botonDeAyuda(copiado == facilidad ? textos.copied : textos.copyAddress, detalle: nil,
                             icono: copiado == facilidad ? "checkmark" : "doc.on.doc", id: facilidad) {
                    copiar(direccion, facilidad)
                }
            }
        case .copiarDireccionIA:
            // Sin la cuenta de Yala lo dice primero y no deja copiar: la IA no vería nada (como «Conecta tu IA» de 2.3).
            let conCuenta = iaTieneCuenta
            if !conCuenta { aviso(textos.needsAccount, id: "integracion_guia_needs_account") }
            direccion(direccionIA)
            botonDeAyuda(copiado == facilidad ? textos.copied : textos.copyAddress, detalle: nil,
                         icono: copiado == facilidad ? "checkmark" : "doc.on.doc", id: facilidad) {
                copiar(direccionIA, facilidad)
            }
            .disabled(!conCuenta)
        case .mandarmeEnlace:
            if let url = BankEmailProvider.gmail.settingsURL(gmailAccount: BankEmailGmailAccount.normalized(gmailCuenta)) {
                ShareLink(item: url) {
                    etiquetaDeAyuda(textos.sendLink, detalle: textos.sendLinkDetail, icono: "square.and.arrow.up")
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("integracion_guia_fac_\(facilidad.rawValue)")
            }
        case .abrirCorreo:
            botonDeAyuda(textos.openMail(eleccion.correo), detalle: eleccion.correo == .gmail ? textos.openGmailDetail : nil,
                         icono: "safari", id: facilidad) {
                let url = eleccion.correo.settingsURL(gmailAccount: BankEmailGmailAccount.normalized(gmailCuenta))
                if let url { openURL(url) }
            }
        case .confirmarGmail:
            confirmarGmail
        case .abrirIA:
            botonDeAyuda(textos.openIA(eleccion.ia.displayName), detalle: textos.openIADetail, icono: "arrow.up.forward.app",
                         id: facilidad) { abrir(Self.webDeLaIA(eleccion.ia)) }
        case .abrirMisAtajos:
            // El botón de Apple, encima y transparente: es lo único que abre la página de Yala en Atajos
            // (`ShortcutsPageOpener.swift`; `shortcuts://` abre siempre «Todos los atajos»).
            etiquetaDeAyuda(textos.openMyShortcuts, detalle: nil, icono: "square.on.square")
                .allowsHitTesting(false)
                .overlay { ShortcutsPageButtonOverlay() }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(textos.openMyShortcuts)
                .accessibilityAddTraits(.isButton)
                .accessibilityIdentifier("integracion_guia_fac_\(facilidad.rawValue)")
        }
    }

    /// La confirmación de Gmail: el enlace en cuanto llega (desde 2025 Gmail no pide el código), el código si un correo
    /// viejo lo trae, o buscar otra vez. Yala lo busca solo cada 10 s mientras el paso está a la vista.
    @ViewBuilder
    private var confirmarGmail: some View {
        let textos = L10n.IntegracionesGuias24.self
        switch GmailConfirmationStepLogic.offer(for: correo.info) {
        case .link(let url):
            botonDeAyuda(textos.confirmLink, detalle: nil, icono: "arrow.up.forward.app", id: .confirmarGmail) { openURL(url) }
        case .code(let codigo):
            botonDeAyuda(copiado == .confirmarGmail ? textos.copied : textos.confirmCode(codigo), detalle: nil,
                         icono: "doc.on.doc", id: .confirmarGmail) { copiar(codigo, .confirmarGmail) }
        case .alreadyWorking:
            Label(textos.confirmDone, systemImage: "checkmark.circle.fill")
                .font(DS.Typography.bodyBold)
                .foregroundStyle(.thAccentText)
                .accessibilityIdentifier("integracion_guia_confirm_done")
        case .search:
            // Busca sola cada 10 s mientras se ve (`GmailConfirmationStatusView`, la de la guía de 2.3), dice cuánto
            // falta y, si no llega, ofrece abrir Gmail. El botón espera su turno entre una búsqueda y otra.
            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                botonDeAyuda(correo.gmailSearch.isSearching ? textos.confirmSearching : textos.confirmSearch, detalle: nil,
                             icono: "arrow.clockwise", id: .confirmarGmail) {
                    Task { await correo.searchGmailConfirmationByHand() }
                }
                .disabled(!correo.gmailSearch.canSearchByHand)
                GmailConfirmationStatusView(
                    model: correo,
                    gmailSettingsURL: BankEmailProvider.gmail.settingsURL(
                        gmailAccount: BankEmailGmailAccount.normalized(gmailCuenta)))
            }
        }
    }

    private func botonDeAyuda(
        _ titulo: String, detalle: String?, icono: String, id: IntegracionGuiaFacilidad, accion: @escaping () -> Void
    ) -> some View {
        Button(action: accion) {
            etiquetaDeAyuda(titulo, detalle: detalle, icono: icono)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("integracion_guia_fac_\(id.rawValue)")
    }

    /// Un botón de ayuda: superficie sólida (va dentro del scroll), icono a la izquierda y una línea de detalle.
    private func etiquetaDeAyuda(_ titulo: String, detalle: String?, icono: String) -> some View {
        HStack(spacing: DS.Spacing.md) {
            Image(systemName: icono)
                .font(DS.Typography.bodyBold)
                .foregroundStyle(.thAccentText)
                .frame(width: 24)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(titulo)
                    .font(DS.Typography.bodyBold)
                    .foregroundStyle(.thPrimaryText)
                    .fixedSize(horizontal: false, vertical: true)
                if let detalle {
                    Text(detalle)
                        .font(DS.Typography.labelSmall)
                        .foregroundStyle(.thSecondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(DS.Spacing.md)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .contentControlFill(RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous))
        .contentShape(Rectangle())
    }

    // MARK: - Acciones

    private func copiar(_ texto: String, _ facilidad: IntegracionGuiaFacilidad) {
        UIPasteboard.general.string = texto
        DS.Haptic.success()
        copiado = facilidad
        UIAccessibility.post(notification: .announcement, argument: L10n.IntegracionesGuias24.copied)
    }

    private func abrir(_ direccion: String) {
        guard let url = URL(string: direccion) else { return }
        openURL(url)
    }

    private func guardarGmail() {
        if let cuenta = BankEmailGmailAccount.normalized(gmailCuenta) { BankEmailGmailAccount.save(cuenta) }
    }

    /// La web de cada IA: con la app instalada, iOS la abre en la app. Abrir directo en «Conectores» no está verificado.
    static func webDeLaIA(_ ia: ConectaTuIALogic.Provider) -> String {
        switch ia {
        case .claude: "https://claude.ai/"
        case .chatgpt: "https://chatgpt.com/"
        case .grok: "https://grok.com/"
        }
    }

    /// Lo que el paso necesita del servidor: la dirección de correo de Yala. La búsqueda del correo de Gmail la lleva
    /// `GmailConfirmationStatusView` mientras el paso de confirmar está a la vista.
    private func alAparecer() async {
        guard guia == .correos, correosTieneCuenta else { return }
        if correo.info == nil { await correo.refresh() }
    }
}
