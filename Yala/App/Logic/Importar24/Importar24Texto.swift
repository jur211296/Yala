//
//  Importar24Texto.swift
//  Yala
//
//  Tutoriales y guías 2.4, parte 2: los textos de «Empieza con tu último mes» (importar el último estado de cuenta al
//  terminar la bienvenida) y del aviso del Panel vacío. `importar24.*` en `Importar24.strings`, los 16 idiomas, leídos
//  con el idioma de la app como `L10n.IntegracionesGuias24`. Lo que comparte con las guías de Integraciones («Salir»,
//  «x de n», «Atrás», «¿Tienes problemas?») sale de su tabla: es el mismo componente.
//

import Foundation

extension L10n {
    enum Importar24 {
        static let tabla = "Importar24"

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

        static func s(_ key: String) -> String { string("importar24.\(key)") }

        static func format(_ key: String, _ args: CVarArg...) -> String {
            String(format: s(key), locale: LanguageManager.resolved.locale, arguments: args)
        }

        // MARK: - Arriba

        static var title: String { s("title") }

        // MARK: - Paso 1 · Elegir

        static var chooseTitle: String { s("choose.title") }
        static var chooseBody: String { s("choose.body") }
        static var pdf: String { s("choose.pdf") }
        static var pdfSub: String { s("choose.pdf.sub") }
        static var pdfSubGift: String { s("choose.pdf.gift") }
        static var table: String { s("choose.table") }
        static var tableSub: String { s("choose.table.sub") }
        static var tableSubFree: String { s("choose.table.free") }
        static var withoutPro: String { s("choose.withoutPro") }
        static var privacy: String { s("choose.privacy") }
        static var notAtHand: String { s("choose.notAtHand") }
        static var startBlank: String { s("choose.blank") }
        static var chooseFile: String { s("choose.file") }

        // MARK: - Paso 2 · Leer

        static var readTitle: String { s("read.title") }
        static func opening(_ file: String) -> String { format("read.opening", file) }
        static func readingPages(_ count: Int) -> String {
            count == 1 ? s("read.pages.one") : format("read.pages.other", count)
        }
        static func readingPage(_ page: Int, of total: Int) -> String { format("read.page", page, total) }
        static func records(_ count: Int) -> String {
            count == 1 ? s("records.one") : format("records.other", count)
        }
        static func readRecords(_ count: Int) -> String { format("read.done", records(count)) }
        static func pagesFailed(_ pages: [Int]) -> String {
            pages.count == 1
                ? format("read.failed.one", pageList(pages))
                : format("read.failed.other", pageList(pages))
        }
        /// Las que se quedaron sin tiempo: no es que no se lean, es que hay que volver a intentarlo.
        static func pagesTimedOut(_ pages: [Int]) -> String {
            pages.count == 1
                ? format("read.timedOut.one", pageList(pages))
                : format("read.timedOut.other", pageList(pages))
        }
        /// Por qué falló cada página, una línea por motivo: las que no se leen bien y las que tardaron demasiado.
        static func failedReasons(_ failed: [Int], timedOut: [Int]) -> [String] {
            let late = failed.filter(timedOut.contains)
            let unreadable = failed.filter { !timedOut.contains($0) }
            return (unreadable.isEmpty ? [] : [pagesFailed(unreadable)]) + (late.isEmpty ? [] : [pagesTimedOut(late)])
        }
        /// La línea del resultado con páginas sin leer: un motivo por renglón.
        static func failedLine(_ failed: [Int], timedOut: [Int]) -> String {
            failedReasons(failed, timedOut: timedOut).joined(separator: "\n")
        }
        /// No se leyó nada y fue por la espera: qué páginas tardaron. `nil` si falló por otra cosa.
        static func timedOutNote(_ failure: ImageEntryFailure, timedOut: [Int]) -> String? {
            failure == .generic && !timedOut.isEmpty ? pagesTimedOut(timedOut) : nil
        }
        static func partial(records count: Int, pages: [Int]) -> String {
            pages.count == 1
                ? format("read.partial.one", records(count), pageList(pages))
                : format("read.partial.other", records(count), pageList(pages))
        }
        static func continueWith(_ count: Int) -> String {
            count == 1 ? s("read.continue.one") : format("read.continue.other", count)
        }
        static func readAgain(_ pages: [Int]) -> String {
            pages.count == 1
                ? format("read.again.one", pageList(pages))
                : format("read.again.other", pageList(pages))
        }
        static func pagesLeftOut(_ read: Int) -> String { format("read.leftOut", read) }
        static var seeWhatIRead: String { s("read.see") }
        static var nothingTitle: String { s("read.nothing.title") }
        static var nothingBody: String { s("read.nothing.body") }
        static var noConnection: String { s("read.noConnection") }
        static var genericError: String { s("read.error") }
        static var unreadableFile: String { s("read.unreadable") }
        static var tryAgain: String { s("read.tryAgain") }
        static var otherFile: String { s("read.otherFile") }

        /// «1 y 2», «1, 2 y 3», con la conjunción del idioma de la app.
        static func pageList(_ pages: [Int]) -> String {
            let formatter = ListFormatter()
            formatter.locale = LanguageManager.resolved.locale
            let texts = pages.sorted().map { String($0) }
            return formatter.string(from: texts) ?? texts.joined(separator: ", ")
        }

        // MARK: - Paso 3 · Esto leí

        static var reviewTitle: String { s("review.title") }
        static func range(_ from: String, _ to: String) -> String { format("review.range", from, to) }
        static var accountTitle: String { s("account.title") }
        static var accountName: String { s("account.name") }
        static var accountKind: String { s("account.kind") }
        static func balanceOn(_ date: String) -> String { format("account.balanceOn", date) }
        static var balanceNoDate: String { s("account.balance") }
        static var balanceHelp: String { s("account.balanceHelp") }
        static func save(_ count: Int) -> String {
            count == 1 ? s("review.save.one") : format("review.save.other", count)
        }
        static var toInbox: String { s("review.inbox") }
        static var tableAllRows: String { s("review.tableAll") }
        static var saveFailed: String { s("review.saveFailed") }

        // MARK: - Listo

        static var doneTitle: String { s("done.title") }
        static func doneSaved(account: String, count: Int) -> String { format("done.saved", account, records(count)) }
        static func doneInbox(account: String, count: Int) -> String { format("done.inbox", account, records(count)) }
        static var doneStep: String { s("done.step") }
        static var goToPanel: String { s("done.panel") }

        // MARK: - «No lo tengo a mano»

        static var notAtHandTitle: String { s("notAtHand.title") }
        static var notAtHandBody: String { s("notAtHand.body") }
        static var remindTomorrow: String { s("notAtHand.remind") }
        static var startByHand: String { s("notAtHand.byHand") }

        // MARK: - Aviso del Panel vacío (I3)

        static var noticeTitleToday: String { s("notice.title") }
        static var noticeTitleReminder: String { s("notice.titleReminder") }
        static var noticeBody: String { s("notice.body") }
        static var noticeAction: String { s("notice.action") }

        // MARK: - «¿Tienes problemas?»

        static var problemsBody: String { s("problems.body") }
    }
}
