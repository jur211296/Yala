//
//  IntegracionesGuiasTexto.swift
//  Yala
//
//  Los textos de las guías de Integraciones (2.4, parte 2): `integracionesGuia.*` en `IntegracionesGuias24.strings`, los
//  16 idiomas, leídos con el idioma de la app como `L10n.Integraciones24`. Salen de la tabla «Textos» y de «Pasos
//  exactos» de la ronda 2. Los nombres de lo que se toca en iOS («Previsualización», «Cartera», «Automatización») son los
//  de iOS en ese idioma; el de la acción de Atajos («Registrar movimiento desde texto») no se cambia (decisión 16).
//

import Foundation

extension L10n {
    enum IntegracionesGuias24 {
        static let tabla = "IntegracionesGuias24"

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

        static func s(_ key: String) -> String { string("integracionesGuia.\(key)") }

        static func format(_ key: String, _ args: CVarArg...) -> String {
            String(format: s(key), locale: LanguageManager.resolved.locale, arguments: args)
        }

        // MARK: - Arriba y abajo

        static var exit: String { s("exit") }
        static var exitHint: String { s("exit.hint") }
        static func stepOf(_ n: Int, _ total: Int) -> String { format("stepOf", n, total) }
        static var dots: String { s("dots") }
        static func dotSeen(_ n: Int) -> String { format("dot.seen", n) }
        static func dotNotYet(_ n: Int) -> String { format("dot.notYet", n) }
        static var back: String { s("back") }
        static var next: String { s("next") }
        static var readyToTest: String { s("readyToTest") }
        static func inApp(_ app: String) -> String { format("inApp", app) }
        static var problems: String { L10n.Integraciones24.problems }

        static func appName(_ app: IntegracionGuiaApp) -> String {
            switch app {
            case .yala: "Yala"
            case .ajustes: s("app.settings")
            case .atajos: s("app.shortcuts")
            case .safari: "Safari"
            case .claude: "Claude"
            case .chatgpt: "ChatGPT"
            case .grok: "Grok"
            }
        }

        /// El nombre de la app que avisa en los botones de elegir: la marca, u «Otra app».
        static func noticeAppChoice(_ bank: BankNoticeBank) -> String { bank == .other ? s("app.other") : bank.brandName }
        /// El nombre dentro de una frase: «luego Yape», o «luego tu app».
        static func noticeAppInText(_ bank: BankNoticeBank) -> String { bank == .other ? s("app.yours") : bank.brandName }

        // MARK: - Pasos

        /// La clave de texto de un paso. Los que dicen lo mismo en dos guías comparten texto.
        static func clave(_ paso: IntegracionGuiaPaso) -> String {
            switch paso.id {
            case "applePay.mas": "avisos.mas"
            case "applePay.accion": "applePay.accion"
            default: paso.id
            }
        }

        static func titulo(_ paso: IntegracionGuiaPaso, eleccion: IntegracionGuiaEleccionHecha) -> String {
            let key = "paso.\(clave(paso)).titulo"
            switch paso.id {
            case "avisos.appDelAviso": return format(key, noticeAppInText(eleccion.app))
            default: return s(key)
            }
        }

        static func cuerpo(
            _ paso: IntegracionGuiaPaso, eleccion: IntegracionGuiaEleccionHecha, sistema: BankNoticeGuideVersion
        ) -> String {
            let key = "paso.\(clave(paso)).cuerpo"
            let app = noticeAppInText(eleccion.app)
            switch paso.id {
            case "avisos.mas", "applePay.mas":
                return sistema == .ios27 ? s(key) : L10n.CapturaAtajoParte2.Bank.guideStep2Detail
            case "avisos.notificacion":
                return sistema == .ios27 ? s(key) : L10n.CapturaAtajoParte2.Bank.guideStep3Detail(app)
            case "avisos.previsualizacion", "avisos.appDelAviso":
                return format(key, app)
            case "avisos.campoApp":
                return format(key, noticeAppChoice(eleccion.app))
            case "correos.direccion":
                return format(key, eleccion.correo.name)
            case "ia.direccion":
                return format(key, eleccion.ia.displayName)
            default:
                return s(key)
            }
        }

        // MARK: - Lo que Yala deja listo

        static var openShortcuts: String { s("fac.openShortcuts") }
        static var openShortcutsDetail: String { s("fac.openShortcuts.detail") }
        static var copyYala: String { s("fac.copyYala") }
        static var copyYalaDetail: String { s("fac.copyYala.detail") }
        static var copied: String { s("fac.copied") }
        static var copyAddress: String { s("fac.copyAddress") }
        static var sendLink: String { s("fac.sendLink") }
        static var sendLinkDetail: String { s("fac.sendLink.detail") }
        static func openMail(_ provider: BankEmailProvider) -> String { format("fac.openMail", provider.name) }
        static var openGmailDetail: String { s("fac.openGmail.detail") }
        static var gmailAccount: String { s("fac.gmailAccount") }
        static var gmailForwardsEverything: String { s("gmail.forwardsEverything") }
        static var confirmSearching: String { s("fac.confirm.searching") }
        static var confirmSearch: String { s("fac.confirm.search") }
        static var confirmLink: String { s("fac.confirm.link") }
        static func confirmCode(_ code: String) -> String { format("fac.confirm.code", code) }
        static var confirmDone: String { s("fac.confirm.done") }
        static func openIA(_ name: String) -> String { format("fac.openIA", name) }
        static var openIADetail: String { s("fac.openIA.detail") }
        static var openMyShortcuts: String { s("fac.openMyShortcuts") }
        static var addressLoading: String { s("address.loading") }
        static var addressFailed: String { s("address.failed") }
        static var retry: String { s("address.retry") }
        static var needsAccount: String { s("address.needsAccount") }

        // MARK: - El último paso

        static var waitingTitle: String { s("listen.title") }
        static func waitingTest(_ guia: IntegracionGuiaID, eleccion: IntegracionGuiaEleccionHecha) -> String {
            switch guia {
            case .avisos: format("listen.test.avisos", noticeAppInText(eleccion.app))
            case .applePay: s("listen.test.applePay")
            case .correos: s("listen.test.correos")
            case .ia: format("listen.test.ia", eleccion.ia.displayName)
            case .siri: s("listen.test.siri")
            }
        }
        static var sample: String { s("listen.sample") }
        static func sampleUnderstood(_ what: String) -> String { format("listen.sample.understood", what) }
        static var sampleNotUnderstood: String { s("listen.sample.notUnderstood") }
        static var later: String { s("listen.later") }
        static var arrivedTitle: String { s("arrived.title") }
        static var arrivedBody: String { s("arrived.body") }
        static var arrivedInbox: String { s("arrived.inbox") }
        static var arrivedSee: String { s("arrived.see") }
        static var arrivedFinish: String { s("arrived.finish") }

        // MARK: - Entradas

        static var tutorialsSection: String { s("tutorials.section") }
        static var siriSeeSteps: String { s("siri.seeSteps") }
        static func guideTitle(_ guia: IntegracionGuiaID) -> String { s("guide.\(guia.rawValue)") }
        static func stepsCount(_ n: Int) -> String { format("stepsCount", n) }
    }
}
