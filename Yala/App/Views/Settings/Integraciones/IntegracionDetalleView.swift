//
//  IntegracionDetalleView.swift
//  Yala
//
//  El detalle de una integración: lo que abre su fila en Integraciones (2.4, parte 1). Sin conectar dice qué hace falta
//  y cuánto tarda, con «Empezar» (o «Seguir donde quedaste»). Conectada enseña el estado, el interruptor dentro, «Ver
//  los pasos otra vez» y «¿Tienes problemas?». Sin cuenta de Yala, Correos y las IA dicen por qué la necesitan.
//  El interruptor: en Avisos de apps pausa por app; en Apple Pay pausa; en las IA, apagarlo desconecta (con
//  confirmación); Correos no lleva (se deja de reenviar borrando el filtro).
//  En esta parte, «Empezar» y «Ver los pasos otra vez» abren las pantallas de hoy; la parte 2 las reemplaza.
//

import SwiftData
import SwiftUI

struct IntegracionDetalleView: View {
    let kind: IntegracionKind

    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var appPreferences

    @State private var estado = IntegracionesEstado.compartido
    @State private var muestraAyuda = false
    @State private var muestraProblemas = false
    @State private var confirmaDesconectar = false
    @State private var copiada = false
    /// Sube al cancelar «Desconectar»: rehace el interruptor de la IA, que vuelve a encendido.
    @State private var desconexionesCanceladas = 0
    /// Sube cada vez que el detalle aparece: el avance de las guías de un paso por pantalla (2.4, parte 2) vive en
    /// `UserDefaults` y nadie lo observa, así que al volver de «Salir» el botón tiene que releerlo.
    @State private var apariciones = 0

    var body: some View {
        let correosTieneCuenta = IntegracionesCuenta.correos()
        let iaTieneCuenta = IntegracionesCuenta.ia()
        let cuenta = IntegracionesCuenta.id()
        let foto = estado.foto(correosTieneCuenta: correosTieneCuenta, iaTieneCuenta: iaTieneCuenta, cuenta: cuenta)
        let chip = IntegracionChipLogic.chip(kind, foto: foto)
        YalaSettingsList {
            cabecera(chip)
            switch chip {
            case .necesitaTuCuenta:
                sinCuenta
            case .sinConectar:
                sinConectar
            default:
                conectada(chip, cuenta: cuenta)
            }
            acciones(conectada: chip.estaConectada)
        }
        .yalaScreenBackground(.subtle)
        .navigationTitle(kind.nombre)
        .navigationBarTitleDisplayMode(.inline)
        .swipeBack()
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                YalaToolbarButton(systemName: "chevron.left", label: L10n.Action.back) { dismiss() }
            }
            ToolbarItem(placement: .topBarTrailing) {
                YalaToolbarButton(systemName: "questionmark", label: L10n.Integraciones24.helpButton) {
                    muestraAyuda = true
                }
                .accessibilityIdentifier("integracion_help")
            }
        }
        .sheet(isPresented: $muestraAyuda) {
            IntegracionesAyudaSheet(resaltada: kind)
        }
        .sheet(isPresented: $muestraProblemas) {
            IntegracionProblemasSheet(kind: kind)
        }
        .alert(L10n.Integraciones24.iaDisconnectTitle(kind.nombre), isPresented: $confirmaDesconectar) {
            Button(L10n.Integraciones24.cancel, role: .cancel) { desconexionesCanceladas += 1 }
            Button(L10n.Integraciones24.iaDisconnectConfirm, role: .destructive) {
                guard let proveedor = kind.ia else { return }
                Task {
                    await estado.desconectar(proveedor, cuenta: IntegracionesCuenta.id())
                    if !estado.ia.disconnectFailed { DS.Haptic.warning() }
                }
            }
        } message: {
            Text(L10n.Integraciones24.iaDisconnectBody(kind.nombre))
        }
        .onAppear {
            estado.refrescarLocal(context: modelContext)
            apariciones += 1
        }
        .task { await refrescarRemoto() }
        .onChange(of: scenePhase) { _, fase in
            guard fase == .active else { return }
            estado.refrescarLocal(context: modelContext)
            Task { await refrescarRemoto() }
        }
        .accessibilityIdentifier("integracion_detail_\(kind.rawValue)")
    }

    private func refrescarRemoto() async {
        await estado.refrescarRemoto(
            correosTieneCuenta: IntegracionesCuenta.correos(),
            iaTieneCuenta: IntegracionesCuenta.ia(),
            cuenta: IntegracionesCuenta.id())
    }

    // MARK: - Cabecera

    private func cabecera(_ chip: IntegracionChip) -> some View {
        YalaSettingsSection {
            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                AdaptiveRowStack(
                    leading: {
                        HStack(spacing: DS.Spacing.md) {
                            IntegracionIcono(kind: kind, lado: 44)
                            Text(kind.nombre)
                                .font(DS.Typography.title3)
                                .foregroundStyle(.thPrimaryText)
                                .accessibilityAddTraits(.isHeader)
                        }
                    },
                    trailing: {
                        IntegracionChipView(chip: chip, identifier: "integracion_chip")
                    })
                Text(kind.descripcion)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.thSecondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, DS.Spacing.xs)
            .accessibilityElement(children: .combine)
        }
    }

    // MARK: - Sin cuenta, sin conectar

    private var sinCuenta: some View {
        YalaSettingsSection(L10n.Integraciones24.accountHeader) {
            Text(L10n.Integraciones24.accountBody)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.thPrimaryText)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, DS.Spacing.xxs)
                .accessibilityIdentifier("integracion_needs_account")
            NavigationLink(value: ProfileDestination.storageMode) {
                Text(L10n.Integraciones24.accountButton)
                    .font(DS.Typography.bodyBold)
                    .foregroundStyle(.thAccentText)
            }
            .accessibilityIdentifier("integracion_move_to_account")
        }
    }

    private var sinConectar: some View {
        YalaSettingsSection(L10n.Integraciones24.needHeader) {
            Text(kind.queNecesitas)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.thPrimaryText)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, DS.Spacing.xxs)
            NavigationLink(value: kind.guia) {
                Text(tieneAvance ? L10n.Integraciones24.resume : L10n.Integraciones24.start)
                    .font(DS.Typography.bodyBold)
                    .foregroundStyle(.thAccentText)
            }
            .accessibilityIdentifier("integracion_start")
        }
    }

    private var tieneAvance: Bool {
        switch kind {
        case .correos: estado.correosAvance
        case .applePay: estado.applePayAvance
        // Las guías de un paso por pantalla (2.4, parte 2) guardan su avance también en Avisos y en las IA.
        case .avisos, .claude, .chatgpt, .grok:
            apariciones >= 0 && IntegracionGuiaProgresoStore.tieneAvance(IntegracionGuiaID.de(kind).progresoID)
        case .siri: false
        }
    }

    // MARK: - Conectada

    @ViewBuilder
    private func conectada(_ chip: IntegracionChip, cuenta: String?) -> some View {
        switch kind {
        case .avisos: avisos
        case .applePay: applePay
        case .correos: correos
        case .siri: siri
        case .claude, .chatgpt, .grok: asistente(chip)
        }
    }

    // Avisos de apps: una fila por app con su interruptor, y «Añadir otra app».
    @ViewBuilder
    private var avisos: some View {
        let calladas = estado.apps.filter { if case .silent = $0.status { true } else { false } }
        YalaSettingsSection(L10n.Integraciones24.appsHeader) {
            ForEach(estado.apps) { app in
                IntegracionInterruptor(
                    encendido: app.status != .paused,
                    alCambiar: { estado.pausarApp(app.bank, !$0, context: modelContext) }
                ) {
                    HStack(spacing: DS.Spacing.md) {
                        BankNoticeBankBadge(bank: app.bank)
                        VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                            Text(nombreApp(app.bank))
                                .font(DS.Typography.bodyBold)
                                .foregroundStyle(.thPrimaryText)
                            Text(lineaApp(app))
                                .font(DS.Typography.labelSmall)
                                .foregroundStyle(.thSecondaryText)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .accessibilityLabel("\(L10n.Integraciones24.appToggle(nombreApp(app.bank))), \(lineaApp(app))")
                .accessibilityIdentifier("integracion_app_toggle_\(app.bank.rawValue)")
            }
            NavigationLink(value: ProfileDestination.bankNotices) {
                Label(L10n.Integraciones24.appsAdd, systemImage: "plus")
                    .font(DS.Typography.body)
                    .foregroundStyle(.thAccentText)
            }
            .accessibilityIdentifier("integracion_add_app")
        } footer: {
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                Text(L10n.Integraciones24.appsFooter)
                ForEach(calladas) { app in
                    Text(L10n.Integraciones24.appsSilentFooter(nombreApp(app.bank)))
                }
            }
        }
        YalaSettingsSection(L10n.Integraciones24.accountsHeader) {
            ForEach(estado.apps) { app in
                NavigationLink(value: ProfileDestination.integracionCuentaApp(app.bank)) {
                    VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                        Text(L10n.Integraciones24.accountFor(nombreApp(app.bank)))
                            .font(DS.Typography.body)
                            .foregroundStyle(.thPrimaryText)
                        Text(L10n.Integraciones24.accountForDetail)
                            .font(DS.Typography.labelSmall)
                            .foregroundStyle(.thSecondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.vertical, DS.Spacing.xxs)
                }
                .accessibilityIdentifier("integracion_app_account_\(app.bank.rawValue)")
            }
        }
    }

    private func nombreApp(_ bank: BankNoticeBank) -> String {
        BankNoticeBankView.displayName(
            bank,
            offersPeruvianBanks: BankNoticeChoiceLogic.offersPeruvianBanks(
                regionCode: Locale.current.region?.identifier,
                mainCurrencyCode: appPreferences.defaultCurrencyCode.rawValue))
    }

    private func lineaApp(_ app: IntegracionesEstado.AppDetalle) -> String {
        switch app.status {
        case .paused: L10n.Integraciones24.appPaused
        case .silent(let days, _): L10n.Integraciones24.appSilent(days)
        case .waiting: L10n.Integraciones24.appWaiting
        case .working(let last):
            app.leidosEsteMes > 0
                ? L10n.Integraciones24.appWorking(Self.relativo(last), app.leidosEsteMes)
                : L10n.Integraciones24.appLast(Self.relativo(last))
        }
    }

    // Apple Pay: el interruptor pausa.
    private var applePay: some View {
        YalaSettingsSection(L10n.Integraciones24.statusHeader) {
            IntegracionInterruptor(
                encendido: !estado.applePayEnPausa,
                alCambiar: { estado.pausarApplePay(!$0, context: modelContext) }
            ) {
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(L10n.Integraciones24.applePayActive)
                        .font(DS.Typography.body)
                        .foregroundStyle(.thPrimaryText)
                    Text(estado.applePayEnPausa
                         ? L10n.Integraciones24.applePayPausedDetail : L10n.Integraciones24.applePayActiveDetail)
                        .font(DS.Typography.labelSmall)
                        .foregroundStyle(.thSecondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .accessibilityIdentifier("integracion_applepay_toggle")
            Text(estado.applePayUltimo.map { L10n.Integraciones24.applePayLast(Self.relativo($0)) }
                 ?? L10n.Integraciones24.applePayNoneYet)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.thSecondaryText)
        }
    }

    // Correos: sin interruptor. El estado, la dirección y «Leer correos de alguien más».
    private var correos: some View {
        Group {
            YalaSettingsSection(L10n.Integraciones24.statusHeader) {
                Text(lineaCorreo)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(estado.correoInfo != nil && estado.correoInfo?.lastReceivedAtMs == nil
                                     ? Color(uiColor: .label) : Color(uiColor: .secondaryLabel))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("integracion_mail_status")
            }
            YalaSettingsSection(L10n.Integraciones24.correosAddressHeader) {
                if let direccion = estado.correoInfo?.address {
                    Button {
                        UIPasteboard.general.string = direccion
                        DS.Haptic.success()
                        copiada = true
                    } label: {
                        HStack {
                            Text(direccion)
                                .font(DS.Typography.body.monospaced())
                                .foregroundStyle(.thPrimaryText)
                                .lineLimit(1)
                                .minimumScaleFactor(0.5)
                            Spacer(minLength: DS.Spacing.sm)
                            Image(systemName: copiada ? "checkmark" : "doc.on.doc")
                                .foregroundStyle(.thAccentText)
                                .accessibilityHidden(true)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(direccion)
                    .accessibilityHint(copiada ? L10n.Integraciones24.correosCopied : L10n.Integraciones24.correosCopyHint)
                    .accessibilityIdentifier("integracion_mail_address")
                }
                NavigationLink(value: ProfileDestination.bankEmail) {
                    Text(L10n.Integraciones24.correosOther)
                        .font(DS.Typography.body)
                        .foregroundStyle(.thAccentText)
                }
                .accessibilityIdentifier("integracion_mail_other")
            } footer: {
                Text(L10n.Integraciones24.correosFooter)
            }
        }
    }

    private var lineaCorreo: String {
        guard let info = estado.correoInfo else { return L10n.Integraciones24.correosLoading }
        guard let ms = info.lastReceivedAtMs else { return L10n.Integraciones24.correosNever }
        return L10n.Integraciones24.correosLast(Self.relativo(Date(timeIntervalSince1970: ms / 1000)))
    }

    // Siri: no se puede apagar desde Yala.
    private var siri: some View {
        YalaSettingsSection {
            NavigationLink(value: ProfileDestination.siriShortcuts) {
                Text(L10n.Integraciones24.siriOpen)
                    .font(DS.Typography.body)
                    .foregroundStyle(.thAccentText)
            }
            .accessibilityIdentifier("integracion_siri_open")
        } footer: {
            Text(L10n.Integraciones24.siriFooter)
        }
    }

    // Asistentes: apagar el interruptor desconecta, con confirmación.
    @ViewBuilder
    private func asistente(_ chip: IntegracionChip) -> some View {
        YalaSettingsSection(L10n.Integraciones24.statusHeader) {
            if chip == .vuelveAConectar {
                Text(L10n.Integraciones24.iaLost(kind.nombre))
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.thPrimaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("integracion_ia_lost")
                NavigationLink(value: kind.guia) {
                    Text(L10n.Integraciones24.iaReconnect)
                        .font(DS.Typography.bodyBold)
                        .foregroundStyle(.thAccentText)
                }
                .accessibilityIdentifier("integracion_ia_reconnect")
            } else {
                IntegracionInterruptor(
                    encendido: true,
                    alCambiar: { encendido in if !encendido { confirmaDesconectar = true } }
                ) {
                    VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                        Text(L10n.Integraciones24.iaConnected)
                            .font(DS.Typography.body)
                            .foregroundStyle(.thPrimaryText)
                        Text(L10n.Integraciones24.iaConnectedDetail(kind.nombre))
                            .font(DS.Typography.labelSmall)
                            .foregroundStyle(.thSecondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .id(desconexionesCanceladas)
                .disabled(estado.ia.disconnecting != nil)
                .accessibilityIdentifier("integracion_ia_toggle")
                if let proveedor = kind.ia, let desde = estado.conectadaDesde(proveedor) {
                    Text(L10n.Integraciones24.iaSince(desde.formatted(.dateTime.day().month(.wide))))
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.thSecondaryText)
                }
                if estado.ia.disconnectFailed {
                    Text(L10n.Integraciones24.iaDisconnectFailed)
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.thPrimaryText)
                        .accessibilityIdentifier("integracion_ia_disconnect_failed")
                }
            }
        }
    }

    // MARK: - Acciones de abajo

    private func acciones(conectada: Bool) -> some View {
        YalaSettingsSection {
            if conectada && kind != .siri {
                NavigationLink(value: kind.guia) {
                    Text(L10n.Integraciones24.stepsAgain)
                        .font(DS.Typography.body)
                        .foregroundStyle(.thPrimaryText)
                }
                .accessibilityIdentifier("integracion_steps_again")
            }
            Button {
                muestraProblemas = true
            } label: {
                HStack {
                    Text(L10n.Integraciones24.problems)
                        .font(DS.Typography.body)
                        .foregroundStyle(.thAccentText)
                    Spacer()
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("integracion_problems")
        }
    }

    // MARK: - Fechas

    /// «hace 5 min», «ayer»: con el idioma de la app.
    static func relativo(_ fecha: Date, now: Date = .now) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = LanguageManager.resolved.locale
        formatter.unitsStyle = .full
        formatter.dateTimeStyle = .named
        return formatter.localizedString(for: fecha, relativeTo: now)
    }
}
