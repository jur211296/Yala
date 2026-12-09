//
//  Tutoriales24Texto.swift
//  Yala
//
//  Los textos de «Aprende Yala» (tutoriales 2.4, parte 1): `tutoriales24.*` en `Tutoriales24.strings`, los 16 idiomas,
//  leídos con el idioma de la app como `L10n.IntegracionesGuias24`. Lo de arriba y abajo de los pasos («Salir», «x de n»,
//  «Atrás», «Siguiente», «¿Tienes problemas?») no está aquí: es el de las guías de Integraciones, el mismo texto.
//
//  El nombre de lo que se toca dentro de Yala no se traduce aquí: entra con `%@` desde el texto que pinta la propia app
//  (`L10n.Settings.accounts`, `L10n.Tab.more`…), así el paso dice exactamente lo que se ve en cada idioma.
//

import Foundation

extension L10n {
    enum Tutoriales24 {
        static let tabla = "Tutoriales24"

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

        static func s(_ key: String) -> String { string("tutoriales24.\(key)") }

        static func format(_ key: String, _ args: CVarArg...) -> String {
            String(format: s(key), locale: LanguageManager.resolved.locale, arguments: args)
        }

        // MARK: - La biblioteca

        static var title: String { s("title") }
        static var subtitle: String { s("subtitle") }
        static func essentialsProgress(_ hechos: Int, _ total: Int) -> String { format("essentials.progress", hechos, total) }
        static func groupTitle(_ grupo: Tutorial24Grupo) -> String { s("group.\(grupo.rawValue)") }
        static func rowTitle(_ tutorial: Tutorial24) -> String { s("row.\(tutorial.rawValue).title") }
        static func rowMeta(minutes: Int) -> String { format("row.meta", minutes) }
        static func status(_ estado: Tutorial24Estado) -> String? {
            switch estado {
            case .hecho: s("status.done")
            case .esperandoAviso: s("status.waiting")
            case .noLlegaNada: s("status.nothingArrived")
            case .nuevo: s("status.new")
            case .pronto: s("status.soon")
            case .pendiente: nil
            }
        }
        static var soonHint: String { s("status.soon.hint") }
        static var guidesSection: String { s("guides.section") }
        static var guidesReset: String { s("guides.reset") }
        static var guidesResetDetail: String { s("guides.reset.detail") }
        static var guidesResetDone: String { s("guides.reset.done") }

        // MARK: - La historia

        static func storyTitle(_ tutorial: Tutorial24, _ parte: Int) -> String { s("story.\(tutorial.rawValue).\(parte).title") }
        static func storyBody(_ tutorial: Tutorial24, _ parte: Int) -> String { s("story.\(tutorial.rawValue).\(parte).body") }
        static var storyStart: String { s("story.start") }

        // MARK: - Los pasos

        static var appHomeScreen: String { s("app.homeScreen") }

        /// Título y cuerpo de un paso, con el nombre exacto de lo que se toca cuando el texto lo lleva.
        static func stepTitle(_ paso: Tutorial24Paso) -> String {
            let key = "step.\(paso.id).title"
            return paso.nombreEnTitulo.map { format(key, $0) } ?? s(key)
        }

        static func stepBody(_ paso: Tutorial24Paso) -> String {
            let key = "step.\(paso.id).body"
            return paso.nombreEnCuerpo.map { format(key, $0) } ?? s(key)
        }

        // MARK: - El último paso

        static var doTitle: String { s("do.title") }
        static var doBody: String { s("do.body") }
        static var doBodyHomeScreen: String { s("do.body.homeScreen") }
        static var doGo: String { s("do.go") }
        static var doLater: String { s("do.later") }
        static var doneTitle: String { s("done.title") }
        static func doneBody(_ tutorial: Tutorial24) -> String { s("done.\(tutorial.rawValue)") }
        static var alreadyTitle: String { s("already.title") }
        static var alreadyBody: String { s("already.body") }
        static var finish: String { L10n.IntegracionesGuias24.arrivedFinish }

        // MARK: - El correo que no llega

        static var mailTitle: String { s("mail.nothing.title") }
        static var mailIntro: String { s("mail.nothing.intro") }
        static func mailCause(_ n: Int) -> String { s("mail.nothing.cause\(n)") }
        static var mailStillOpen: String { s("mail.nothing.stillOpen") }
        static var mailBackToGuide: String { s("mail.nothing.backToGuide") }
        static var mailKeepWaiting: String { s("mail.nothing.keepWaiting") }
        static var mailGmailHeader: String { s("mail.nothing.gmail") }

        // MARK: - ¿Tienes problemas?

        static var problemsBody: String { s("problems.body") }
    }
}
