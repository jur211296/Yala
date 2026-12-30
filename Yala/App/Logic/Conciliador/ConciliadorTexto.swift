//
//  ConciliadorTexto.swift
//  Yala
//
//  Los textos del conciliador de 2.4 (`conciliador.*` en `Localizable.strings`, los 16 idiomas), leídos con el idioma de
//  la app como `L10n.Importar24`. Lo que el conciliador comparte con «Empieza con tu último mes» (la página que no se
//  lee, el archivo que no abre, sin conexión) sale de `L10n.Importar24`: es el mismo lector.
//
//  En una tarjeta con día de corte el período es un ciclo, no un mes (card YAL-566): los textos que nombran el período
//  lo detectan solos (`ConciliadorLogica.esMesCalendario`) y dicen «21 nov – 20 dic» o «del 21 nov al 20 dic», con los
//  textos de `L10n.ConciliadorTarjeta`. Así cambian también las pantallas que no saben de tarjetas.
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

    // MARK: - El mes (o el ciclo)

    /// Si el período es un ciclo de tarjeta y no un mes.
    static func esCiclo(_ periodo: DateInterval) -> Bool { !ConciliadorLogica.esMesCalendario(periodo) }

    /// «21 nov» y «20 dic»: el primer y el último día del ciclo (el último es el día de corte).
    static func extremos(_ periodo: DateInterval, locale: Locale = LanguageManager.resolved.locale,
                         calendar: Calendar = .current) -> (desde: String, hasta: String) {
        let formato = DateFormatter()
        formato.locale = locale
        formato.calendar = calendar
        formato.timeZone = calendar.timeZone
        formato.setLocalizedDateFormatFromTemplate("dMMM")
        return (formato.string(from: periodo.start), formato.string(from: periodo.end))
    }

    /// «21 nov – 20 dic», con el idioma de la app. Un ciclo que cierra en otro año lleva el año («21 nov – 20 dic
    /// 2025»): el selector ofrece el ciclo en curso y los 12 cerrados, y el primero y el último caen en las mismas fechas.
    static func rango(_ periodo: DateInterval, locale: Locale = LanguageManager.resolved.locale,
                      calendar: Calendar = .current, ahora: Date = .now) -> String {
        let formato = DateIntervalFormatter()
        formato.locale = locale
        formato.calendar = calendar
        formato.timeZone = calendar.timeZone
        let otroAnio = calendar.component(.year, from: periodo.end) != calendar.component(.year, from: ahora)
        formato.dateTemplate = otroAnio ? "dMMMy" : "dMMM"
        return formato.string(from: periodo.start, to: periodo.end)
    }

    /// «noviembre de 2026», con el idioma de la app; en un ciclo, «21 nov – 20 dic».
    static func mesConAnio(_ mes: DateInterval) -> String {
        if esCiclo(mes) { return rango(mes) }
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

    /// El título de la barra en el resultado: «Noviembre», o «Ciclo» en una tarjeta. Las fechas del ciclo van en la cabecera:
    /// al lado de «Quitar todos» se cortaban («21 de nov – 20 d…»).
    /// Con letra grande el mes también sube a la cabecera (`enLaCabecera`) y la barra dice «Mes».
    static func tituloDelResultado(_ periodo: DateInterval, enLaCabecera: Bool = false) -> String {
        esCiclo(periodo) || enLaCabecera ? rotuloPeriodo(periodo) : mesTitulo(periodo)
    }

    /// «Noviembre», el mes dentro de una frase o de un título; en un ciclo, «21 nov – 20 dic».
    static func mesTitulo(_ mes: DateInterval) -> String {
        if esCiclo(mes) { return rango(mes) }
        return mesSolo(mes).capitalized(with: LanguageManager.resolved.locale)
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
    /// La explicación de Ajustes; en un ciclo de tarjeta habla del ciclo, no del mes.
    static func explicacion(_ periodo: DateInterval) -> String {
        esCiclo(periodo) ? L10n.ConciliadorTarjeta.explicacion : explicacion
    }
    static var regaloEtiqueta: String { s("setup.gift.tag") }
    static var regaloTexto: String { s("setup.gift.body") }
    static var cuenta: String { s("setup.account") }
    static var mes: String { s("setup.month") }
    /// «Mes», o «Ciclo» en una tarjeta con día de corte.
    static func rotuloPeriodo(_ periodo: DateInterval) -> String {
        esCiclo(periodo) ? L10n.ConciliadorTarjeta.ciclo : mes
    }
    static var cambiar: String { s("setup.change") }
    static var pdf: String { s("setup.pdf") }
    static func pdfDetalle(_ paginas: Int) -> String { format("setup.pdf.sub", paginas) }
    static var fotos: String { s("setup.photos") }
    static var fotosDetalle: String { s("setup.photos.sub") }
    static func fotosDetalle(_ periodo: DateInterval) -> String {
        esCiclo(periodo) ? L10n.ConciliadorTarjeta.fotosDetalle : fotosDetalle
    }
    static var privacidad: String { s("setup.privacy") }

    // MARK: - Leyendo

    static func comparando(_ mes: DateInterval) -> String {
        format("reading.title", esCiclo(mes) ? rango(mes) : mesSolo(mes))
    }
    static var pasoLeer: String { s("reading.step.read") }
    static func pasoLeido(_ registros: Int) -> String { plural("reading.step.done", registros) }
    static func pasoComparar(_ mes: DateInterval) -> String {
        guard esCiclo(mes) else { return format("reading.step.compare", mesSolo(mes)) }
        let e = extremos(mes)
        return L10n.ConciliadorTarjeta.pasoComparar(desde: e.desde, hasta: e.hasta)
    }
    static var pasoNombres: String { s("reading.step.names") }
    static var notaLectura: String { s("reading.note") }

    // MARK: - El resultado (A1)

    static func faltan(_ n: Int) -> String { plural("result.title", n) }
    static func resumen(coinciden: Int, montoDistinto: Int, soloEnYala: Int) -> String {
        // «1 coincide», no «1 coinciden».
        coinciden == 1
            ? DetallesConciliacionBandejaTexto.resumenConUno(montoDistinto: montoDistinto, soloEnYala: soloEnYala)
            : format("result.summary", coinciden, montoDistinto, soloEnYala)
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
    static func noComparados(_ n: Int, periodo: DateInterval) -> String {
        esCiclo(periodo) ? L10n.ConciliadorTarjeta.noComparados(n) : noComparados(n)
    }
    static var saldoTerminaria: String { s("result.balance.label") }
    static func bancoDice(_ monto: String) -> String { format("result.balance.bank", monto) }
    static var cuadra: String { s("result.balance.ok") }
    static func aDiferencia(_ monto: String) -> String { format("result.balance.off", monto) }
    static var aLaBandeja: String { s("result.toInbox") }
    static func registrar(_ n: Int, todos: Bool) -> String {
        if n == 0 { return DetallesConciliacionBandejaTexto.registrarNada }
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

    static func cuadraTitulo(_ mes: DateInterval) -> String {
        guard esCiclo(mes) else { return format("state.ok.title", mesTitulo(mes)) }
        let e = extremos(mes)
        return L10n.ConciliadorTarjeta.cuadraTitulo(desde: e.desde, hasta: e.hasta)
    }
    static func cuadraTexto(_ n: Int) -> String { plural("state.ok.body", n) }
    static func vacioTitulo(_ mes: DateInterval) -> String {
        guard esCiclo(mes) else { return format("state.empty.title", mesSolo(mes)) }
        let e = extremos(mes)
        return L10n.ConciliadorTarjeta.vacioTitulo(desde: e.desde, hasta: e.hasta)
    }
    static func vacioTexto(_ n: Int) -> String { plural("state.empty.body", n) }
    /// En un ciclo de tarjeta, «…y empezar el ciclo siguiente cuadrado» en vez de «el mes siguiente».
    static func vacioTexto(_ n: Int, periodo: DateInterval) -> String {
        esCiclo(periodo) ? L10n.ConciliadorTarjeta.vacioTexto(n) : vacioTexto(n)
    }
    static var elegirCategorias: String { s("state.empty.pickCategories") }
    static var paginasTitulo: String { s("state.pages.title") }
    static var paginasNota: String { s("state.pages.note") }
    /// En un ciclo de tarjeta, «…dejaría fuera parte del ciclo» en vez de «parte del mes».
    static func paginasNota(_ periodo: DateInterval) -> String {
        esCiclo(periodo) ? L10n.ConciliadorTarjeta.paginasNota : paginasNota
    }
    static var seguirConLoLeido: String { s("state.pages.continue") }
    static var otraCuentaTitulo: String { s("state.other.title") }
    static func otraCuentaTexto(documento: String, cuenta: String, monedaCuenta: String) -> String {
        format("state.other.body", documento, cuenta, monedaCuenta)
    }
    static var esEstaCuenta: String { s("state.other.force") }
    static var cambiarArchivo: String { s("state.other.changeFile") }

    // MARK: - Listo

    static var listo: String { s("done.title") }
    static func listoCuadra(_ mes: DateInterval) -> String {
        guard esCiclo(mes) else { return format("done.ok", mesTitulo(mes)) }
        let e = extremos(mes)
        return L10n.ConciliadorTarjeta.listoCuadra(desde: e.desde, hasta: e.hasta)
    }

    // MARK: - Tarjetas con dos monedas (card YAL-566)

    /// «Soles», «Dólares»: el nombre corto de la moneda de una línea; el código si la moneda no está en el catálogo.
    static func nombreDeMoneda(_ codigo: String) -> String {
        guard let moneda = CurrencyCode(rawValue: normalizeCurrencyCode(codigo)) else { return codigo }
        return moneda.shortPluralName.capitalized(with: LanguageManager.resolved.locale)
    }
    static func listoA(_ monto: String) -> String { format("done.off", monto) }
    static func listoBandeja(_ n: Int) -> String { plural("done.inbox", n) }
    static func listoRegistre(_ n: Int, cuenta: String) -> String {
        n == 1 ? format("done.registered.one", cuenta) : format("done.registered.other", n, cuenta)
    }
    static func listoMontos(_ n: Int) -> String { plural("done.amounts", n) }
    static func listoMovidos(_ n: Int) -> String { plural("done.moved", n) }
    static func listoSaldo(_ monto: String) -> String { format("done.balance", monto) }
    static func listoSaldoBandeja(_ monto: String) -> String { format("done.balanceInbox", monto) }
    static func listoDeuda(_ monto: String) -> String { format("done.debt", monto) }
    static func listoDeudaBandeja(_ monto: String) -> String { format("done.debtInbox", monto) }

    /// Cómo quedó la cuenta. Una tarjeta que debe lo dice como deuda y en positivo, como la hoja de la tarjeta y la barra
    /// del resultado; una cuenta normal, o una tarjeta con saldo a favor, dice su saldo.
    static func listoComoQuedo(_ saldo: Double, esTarjeta: Bool, aBandeja: Bool, monto: (Double) -> String) -> String {
        let esDeuda = esTarjeta
            && PanelAccountCardLogic.amountKind(isExpensesOnlyMode: false, isCreditCard: true, value: saldo) == .toPay
        guard esDeuda else { return aBandeja ? listoSaldoBandeja(monto(saldo)) : listoSaldo(monto(saldo)) }
        return aBandeja ? listoDeudaBandeja(monto(abs(saldo))) : listoDeuda(monto(abs(saldo)))
    }
    static var notaAjuste: String { s("done.adjustNote") }
    static func ajustar(_ monto: String) -> String { format("done.adjust", monto) }
    static var ajustado: String { s("done.adjusted") }
    static func notaRegalo(hoy: Date = .now) -> String { format("done.gift", diaDelMes(CupoGratisLogica.vuelve(hoy))) }

    // MARK: - La oferta y la Bandeja

    static var proTitulo: String { s("pro.title") }
    static var proEjemplo: String { s("pro.example") }
    /// «Tu próxima conciliación gratis llega el 1 de febrero.»
    static func proVuelve(hoy: Date = .now) -> String { format("pro.next", diaDelMes(CupoGratisLogica.vuelve(hoy))) }

    private static func diaDelMes(_ fecha: Date) -> String {
        let formato = DateFormatter()
        formato.locale = LanguageManager.resolved.locale
        formato.setLocalizedDateFormatFromTemplate("dMMMM")
        return formato.string(from: fecha)
    }
    static var origenBandeja: String { s("inbox.source") }
}
