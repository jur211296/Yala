//
//  IntegracionesTexto.swift
//  Yala
//
//  Los textos de Ajustes › Integraciones (2.4, parte 1): `integraciones24.*` en `Integraciones24.strings`, los 16
//  idiomas, leídos con el idioma de la app (variante → padre → main → la clave), como `L10n.ConectaTuIA`. Los nombres
//  Apple Pay, Siri, Claude, ChatGPT y Grok son marcas y no se traducen: viven en `IntegracionKind.nombre`.
//

import Foundation

extension L10n {
    enum Integraciones24 {
        static let tabla = "Integraciones24"

        static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
            let sentinel = "__YALA_MISSING__"
            var value = resolution.bundle.localizedString(forKey: key, value: sentinel, table: tabla)
            if value == sentinel, let parent = resolution.parentBundle {
                value = parent.localizedString(forKey: key, value: sentinel, table: tabla)
            }
            if value == sentinel {
                value = Bundle.main.localizedString(forKey: key, value: sentinel, table: tabla)
            }
            return value == sentinel ? key : value
        }

        static func s(_ key: String) -> String { string("integraciones24.\(key)") }

        private static func format(_ key: String, _ args: CVarArg...) -> String {
            String(format: s(key), locale: LanguageManager.resolved.locale, arguments: args)
        }

        /// Plural sin `.stringsdict`: `.one`, `.few` (solo polaco) y `.other`. El chip lleva una cifra pequeña.
        private static func plural(_ base: String, _ count: Int) -> String {
            let form = IntegracionesPlural.forma(count, idioma: LanguageManager.resolved.locale.language.languageCode?.identifier)
            let key = "\(base).\(form)"
            let raw = s(key)
            let template = raw == "integraciones24.\(key)" ? s("\(base).other") : raw
            return String(format: template, locale: LanguageManager.resolved.locale, count)
        }

        // Página
        static var title: String { s("title") }
        static var groupSolo: String { s("group.solo") }
        static var groupAsistentes: String { s("group.asistentes") }
        static var lock: String { s("lock") }
        static var helpButton: String { s("help.button") }
        static var nameAvisos: String { s("name.avisos") }
        static var nameCorreos: String { s("name.correos") }
        static func rowHint() -> String { s("row.hint") }

        // Chips
        static var chipSinConectar: String { s("chip.sinConectar") }
        static func chipApps(_ n: Int) -> String { plural("chip.apps", n) }
        static var chipConectado: String { s("chip.conectado") }
        static func chipLeyendo(_ n: Int) -> String { plural("chip.leyendo", n) }
        static var chipEnPausa: String { s("chip.enPausa") }
        static var chipRevisar: String { s("chip.revisar") }
        static var chipVuelveAConectar: String { s("chip.vuelveAConectar") }
        static var chipNecesitaTuCuenta: String { s("chip.necesitaTuCuenta") }
        static var chipListo: String { s("chip.listo") }

        // Qué hace cada una (detalle y hoja «?»)
        static var descAvisos: String { s("desc.avisos") }
        static var descApplePay: String { s("desc.applePay") }
        static var descCorreos: String { s("desc.correos") }
        static var descSiri: String { s("desc.siri") }
        static func descIA(_ nombre: String) -> String { format("desc.ia", nombre) }
        static var descIAGrupo: String { s("desc.iaGrupo") }

        // Hoja «?»
        static var helpTitle: String { s("help.title") }
        static var helpIATitle: String { s("help.iaTitle") }
        static var helpFooter: String { s("help.footer") }
        static var helpDone: String { s("help.done") }

        // Detalle: sin conectar
        static var needHeader: String { s("need.header") }
        static var needAvisos: String { s("need.avisos") }
        static var needApplePay: String { s("need.applePay") }
        static var needCorreos: String { s("need.correos") }
        static var needIA: String { s("need.ia") }
        static var start: String { s("start") }
        static var resume: String { s("resume") }

        // Detalle: sin cuenta
        static var accountHeader: String { s("account.header") }
        static var accountBody: String { s("account.body") }
        static var accountButton: String { s("account.button") }

        // Detalle: conectada
        static var statusHeader: String { s("status.header") }
        static var stepsAgain: String { s("stepsAgain") }
        static var problems: String { s("problems") }

        // Avisos de apps
        static var appsHeader: String { s("apps.header") }
        static var appsAdd: String { s("apps.add") }
        static var appsFooter: String { s("apps.footer") }
        static func appsSilentFooter(_ app: String) -> String { format("apps.silentFooter", app) }
        static var appPaused: String { s("app.paused") }
        static func appSilent(_ days: Int) -> String { plural("app.silent", days) }
        static var appWaiting: String { s("app.waiting") }
        static func appWorking(_ cuando: String, _ esteMes: Int) -> String { format("app.working", cuando, esteMes) }
        static func appLast(_ cuando: String) -> String { format("app.last", cuando) }
        static func appToggle(_ app: String) -> String { format("app.toggle", app) }
        static var accountsHeader: String { s("accounts.header") }
        static func accountFor(_ app: String) -> String { format("accountFor", app) }
        static var accountForDetail: String { s("accountFor.detail") }

        // Apple Pay
        static var applePayActive: String { s("applePay.active") }
        static var applePayActiveDetail: String { s("applePay.activeDetail") }
        static var applePayPausedDetail: String { s("applePay.pausedDetail") }
        static func applePayLast(_ cuando: String) -> String { format("applePay.last", cuando) }
        static var applePayNoneYet: String { s("applePay.noneYet") }

        // Correos
        static func correosLast(_ cuando: String) -> String { format("correos.last", cuando) }
        static var correosNever: String { s("correos.never") }
        static var correosLoading: String { s("correos.loading") }
        static var correosAddressHeader: String { s("correos.addressHeader") }
        static var correosCopyHint: String { s("correos.copyHint") }
        static var correosCopied: String { s("correos.copied") }
        static var correosOther: String { s("correos.other") }
        static var correosFooter: String { s("correos.footer") }

        // Asistentes
        static var iaConnected: String { s("ia.connected") }
        static func iaConnectedDetail(_ nombre: String) -> String { format("ia.connectedDetail", nombre) }
        static func iaSince(_ fecha: String) -> String { format("ia.since", fecha) }
        static func iaLost(_ nombre: String) -> String { format("ia.lost", nombre) }
        static var iaReconnect: String { s("ia.reconnect") }
        static func iaDisconnectTitle(_ nombre: String) -> String { format("ia.disconnectTitle", nombre) }
        static func iaDisconnectBody(_ nombre: String) -> String { format("ia.disconnectBody", nombre) }
        static var iaDisconnectConfirm: String { s("ia.disconnectConfirm") }
        static var iaDisconnectFailed: String { s("ia.disconnectFailed") }
        static var iaLoading: String { s("ia.loading") }
        static var cancel: String { s("cancel") }

        // Siri
        static var siriOpen: String { s("siri.open") }
        static var siriFooter: String { s("siri.footer") }

        // ¿Tienes problemas?
        static var problemsBody: String { s("problems.body") }
        static var problemsSiriBody: String { s("problems.siriBody") }
        static var problemsWeb: String { s("problems.web") }
        static var problemsPDF: String { s("problems.pdf") }
        static var problemsWrite: String { s("problems.write") }
        static var problemsClose: String { s("problems.close") }
    }
}

/// La forma plural de un número pequeño en los idiomas de Yala: «one» y «other», y «few» en polaco (2-4, salvo 12-14).
/// En japonés y chino no hay plural: siempre «other».
nonisolated enum IntegracionesPlural {
    static func forma(_ n: Int, idioma: String?) -> String {
        switch idioma {
        case "ja", "zh":
            return "other"
        case "pl":
            if n == 1 { return "one" }
            let d = n % 10, c = n % 100
            return (2...4).contains(d) && !(12...14).contains(c) ? "few" : "other"
        case "fr":
            return n <= 1 ? "one" : "other"
        default:
            return n == 1 ? "one" : "other"
        }
    }
}
