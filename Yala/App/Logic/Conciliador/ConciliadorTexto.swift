//
//  ConciliadorTexto.swift
//  Yala
//
//  Los textos del conciliador de 2.4 (`conciliador.*` en `Localizable.strings`, los 16 idiomas), leídos con el idioma de
//  la app como `L10n.Importar24`. Lo que el conciliador comparte con «Empieza con tu último mes» (la página que no se
//  lee, el archivo que no abre, sin conexión) sale de `L10n.Importar24`: es el mismo lector.
//

import Foundation

enum ConciliadorTexto {
    static let tabla = "Localizable"

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        let fullKey = "conciliador.\(key)"
        var value = resolution.bundle.localizedString(forKey: fullKey, value: sentinel, table: tabla)
        if value == sentinel, let parent = resolution.parentBundle {
            value = parent.localizedString(forKey: fullKey, value: sentinel, table: tabla)
        }
        if value == sentinel {
            value = Bundle.main.localizedString(forKey: fullKey, value: sentinel, table: tabla)
        }
        return value == sentinel ? fullKey : value
    }

    static func s(_ key: String) -> String { string(key) }

    static func format(_ key: String, _ args: CVarArg...) -> String {
        String(format: s(key), locale: LanguageManager.resolved.locale, arguments: args)
    }

    private static func plural(_ key: String, _ count: Int) -> String {
        count == 1 ? s("\(key).one") : format("\(key).other", count)
    }

    // MARK: - El mes

    /// «noviembre de 2026», con el idioma de la app.
    static func mesConAnio(_ mes: DateInterval) -> String {
        let formato = DateFormatter()
        formato.locale = LanguageManager.resolved.locale
        formato.setLocalizedDateFormatFromTemplate("MMMMyyyy")
        return formato.string(from: mes.start)
    }

    /// «noviembre», con el idioma de la app.
    static func mesSolo(_ mes: DateInterval) -> String {
        let formato = DateFormatter()
        formato.locale = LanguageManager.resolved.locale
        formato.setLocalizedDateFormatFromTemplate("MMMM")
        return formato.string(from: mes.start)
    }

    /// «Noviembre»: el título de las pantallas del resultado.
    static func mesTitulo(_ mes: DateInterval) -> String {
        mesSolo(mes).capitalized(with: LanguageManager.resolved.locale)
    }

    /// «sáb 8», el día de una fila.
    static func dia(_ fecha: Date) -> String {
        let formato = DateFormatter()
        formato.locale = LanguageManager.resolved.locale
        formato.setLocalizedDateFormatFromTemplate("EEEd")
        return formato.string(from: fecha)
    }

    /// «sábado 8 de noviembre», la cabecera de un día.
    static func diaLargo(_ fecha: Date) -> String {
        let formato = DateFormatter()
        formato.locale = LanguageManager.resolved.locale
        formato.setLocalizedDateFormatFromTemplate("EEEEdMMMM")
        return formato.string(from: fecha)
    }

    // MARK: - La fila de la hoja de la cuenta

    static var entradaTitulo: String { s("entry.title") }
    static var entradaSubtitulo: String { s("entry.subtitle") }
    static var insigniaRegalo: String { s("entry.badge.gift") }
    static var insigniaPro: String { s("entry.badge.pro") }

    // MARK: - Antes de leer

    static var titulo: String { s("setup.title") }
    static var explicacion: String { s("setup.body") }
    static var regaloEtiqueta: String { s("setup.gift.tag") }
    static var regaloTexto: String { s("setup.gift.body") }
    static var cuenta: String { s("setup.account") }
    static var mes: String { s("setup.month") }
    static var cambiar: String { s("setup.change") }
    static var pdf: String { s("setup.pdf") }
    static func pdfDetalle(_ paginas: Int) -> String { format("setup.pdf.sub", paginas) }
    static var fotos: String { s("setup.photos") }
    static var fotosDetalle: String { s("setup.photos.sub") }
    static var privacidad: String { s("setup.privacy") }

    // MARK: - Leyendo

    static func comparando(_ mes: DateInterval) -> String { format("reading.title", mesSolo(mes)) }
    static var pasoLeer: String { s("reading.step.read") }
    static func pasoLeido(_ registros: Int) -> String { plural("reading.step.done", registros) }
    static func pasoComparar(_ mes: DateInterval) -> String { format("reading.step.compare", mesSolo(mes)) }
    static var pasoNombres: String { s("reading.step.names") }
    static var notaLectura: String { s("reading.note") }

    // MARK: - El resultado (A1)

    static func faltan(_ n: Int) -> String { plural("result.title", n) }
    static func resumen(coinciden: Int, montoDistinto: Int, soloEnYala: Int) -> String {
        format("result.summary", coinciden, montoDistinto, soloEnYala)
    }
    static var marcarTodos: String { s("result.markAll") }
    static var quitarTodos: String { s("result.unmarkAll") }
    static var seccionMonto: String { s("result.section.amount") }
    static var seccionSolo: String { s("result.section.onlyYala") }
    static func seccionCoinciden(_ n: Int) -> String { format("result.section.match", n) }
    static var ver: String { s("result.show") }
    static var ocultar: String { s("result.hide") }
    static func montoDetalle(yala: String, banco: String) -> String { format("result.amount.detail", yala, banco) }
    static var usarElDelBanco: String { s("result.amount.useBank") }
    static var dejarElMio: String { s("result.amount.keepMine") }
    static func soloDetalle(_ dia: String) -> String { format("result.only.detail", dia) }
    static func moverA(_ cuenta: String) -> String { format("result.only.move", cuenta) }
    static func movidoA(_ cuenta: String) -> String { format("result.only.moved", cuenta) }
    static var dejarloAqui: String { s("result.only.keep") }
    static var otroNombre: String { s("result.match.otherName") }
    static func enElBanco(_ crudo: String) -> String { format("result.match.bank", crudo) }
    static func yMas(_ n: Int) -> String { plural("result.match.more", n) }
    static var notaCoinciden: String { s("result.match.note") }
    static var eligeCategoria: String { s("result.chooseCategory") }
    static var faltaCategoria: String { s("result.needCategory") }
    static func noComparados(_ n: Int) -> String { plural("result.skipped", n) }
    static var saldoTerminaria: String { s("result.balance.label") }
    static func bancoDice(_ monto: String) -> String { format("result.balance.bank", monto) }
    static var cuadra: String { s("result.balance.ok") }
    static func aDiferencia(_ monto: String) -> String { format("result.balance.off", monto) }
    static var aLaBandeja: String { s("result.toInbox") }
    static func registrar(_ n: Int, todos: Bool) -> String {
        if n == 1 { return s("result.register.one") }
        return todos ? format("result.register.all", n) : format("result.register.some", n)
    }
    static func marcar(_ nombre: String) -> String { format("result.mark.a11y", nombre) }
    static var usarElDelBancoVoz: String { s("result.useBank.a11y") }

    // MARK: - Editar una fila

    static var editar: String { s("edit.title") }
    static var nombre: String { s("edit.name") }
    static var categoria: String { s("edit.category") }
    static var comoEnElBanco: String { s("edit.bankSays") }

    // MARK: - Los estados raros

    static func cuadraTitulo(_ mes: DateInterval) -> String { format("state.ok.title", mesTitulo(mes)) }
    static func cuadraTexto(_ n: Int) -> String { plural("state.ok.body", n) }
    static func vacioTitulo(_ mes: DateInterval) -> String { format("state.empty.title", mesSolo(mes)) }
    static func vacioTexto(_ n: Int) -> String { plural("state.empty.body", n) }
    static var elegirCategorias: String { s("state.empty.pickCategories") }
    static var paginasTitulo: String { s("state.pages.title") }
    static var paginasNota: String { s("state.pages.note") }
    static var seguirConLoLeido: String { s("state.pages.continue") }
    static var otraCuentaTitulo: String { s("state.other.title") }
    static func otraCuentaTexto(documento: String, cuenta: String, monedaCuenta: String) -> String {
        format("state.other.body", documento, cuenta, monedaCuenta)
    }
    static var esEstaCuenta: String { s("state.other.force") }
    static var cambiarArchivo: String { s("state.other.changeFile") }

    // MARK: - Listo

    static var listo: String { s("done.title") }
    static func listoCuadra(_ mes: DateInterval) -> String { format("done.ok", mesTitulo(mes)) }
    static func listoA(_ monto: String) -> String { format("done.off", monto) }
    static func listoBandeja(_ n: Int) -> String { plural("done.inbox", n) }
    static func listoRegistre(_ n: Int, cuenta: String) -> String {
        n == 1 ? format("done.registered.one", cuenta) : format("done.registered.other", n, cuenta)
    }
    static func listoMontos(_ n: Int) -> String { plural("done.amounts", n) }
    static func listoMovidos(_ n: Int) -> String { plural("done.moved", n) }
    static func listoSaldo(_ monto: String) -> String { format("done.balance", monto) }
    static func listoSaldoBandeja(_ monto: String) -> String { format("done.balanceInbox", monto) }
    static var notaAjuste: String { s("done.adjustNote") }
    static func ajustar(_ monto: String) -> String { format("done.adjust", monto) }
    static var ajustado: String { s("done.adjusted") }
    static var notaRegalo: String { s("done.gift") }

    // MARK: - La oferta y la Bandeja

    static var proTitulo: String { s("pro.title") }
    static var proEjemplo: String { s("pro.example") }
    static var origenBandeja: String { s("inbox.source") }
}
