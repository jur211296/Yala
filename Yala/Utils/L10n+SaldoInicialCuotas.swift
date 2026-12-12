//
//  L10n+SaldoInicialCuotas.swift
//  Yala
//
//  Los textos de «Pasar a cuotas una parte» del saldo inicial de una tarjeta (card YAL-399). Tabla
//  `SaldoInicialCuotas.strings` en los 16 idiomas, leída con el idioma de la app (variante → padre → main → la clave),
//  como `Cuotas24Text`.
//

import Foundation

enum SaldoInicialCuotasText {
    static let tabla = "SaldoInicialCuotas"

    static func string(_ key: String) -> String {
        let resolution = LanguageManager.resolved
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

    private static func s(_ key: String) -> String { string(key) }
    private static func f(_ key: String, _ args: CVarArg...) -> String {
        String(format: string(key), locale: LanguageManager.resolved.locale, arguments: args)
    }

    /// La nota con que se guarda la parte: es lo que se ve en Registros y en Cuotas.
    static var nota: String { s("saldoCuotas.note") }

    // MARK: Detalle del registro

    static var filaPasar: String { s("saldoCuotas.row.convert") }

    // MARK: Formulario

    static var tituloNuevo: String { s("saldoCuotas.title.new") }
    static var tituloEditar: String { s("saldoCuotas.title.edit") }
    static func intro(_ saldo: String) -> String { f("saldoCuotas.intro %@", saldo) }
    static var cuantoHeader: String { s("saldoCuotas.section.howMuch") }
    static var monto: String { s("saldoCuotas.amount") }
    static func montoPie(_ disponible: String) -> String { f("saldoCuotas.amount.footer %@", disponible) }
    static var cuotasQueQuedan: String { s("saldoCuotas.installments") }
    static var cuota: String { s("saldoCuotas.installment") }
    static var cuotaPie: String { s("saldoCuotas.installment.footer") }
    static var proxima: String { s("saldoCuotas.next") }
    static func proximaPie(_ proxima: String, _ ultima: String) -> String {
        f("saldoCuotas.next.footer %1$@ %2$@", proxima, ultima)
    }
    static var proximaSinFechas: String { s("saldoCuotas.next.noCardDates") }
    static var asiQuedaHeader: String { s("saldoCuotas.result.title") }
    static var asiQuedaSaldoInicial: String { s("saldoCuotas.result.initial") }
    static var asiQuedaEnCuotas: String { s("saldoCuotas.result.installments") }
    static var asiQuedaDebes: String { s("saldoCuotas.result.total") }
    static var asiQuedaPie: String { s("saldoCuotas.result.footer") }
    static var faltaMonto: String { s("saldoCuotas.error.noAmount") }
    static func pasaDelSaldo(_ disponible: String) -> String { f("saldoCuotas.error.tooMuch %@", disponible) }

    // MARK: Deshacer

    static var devolver: String { s("saldoCuotas.undo") }
    static var devolverTitulo: String { s("saldoCuotas.undo.title") }
    static var devolverMensaje: String { s("saldoCuotas.undo.message") }

    /// Todas las claves, para el test de los 16 idiomas.
    static let claves = [
        "saldoCuotas.note", "saldoCuotas.row.convert", "saldoCuotas.title.new", "saldoCuotas.title.edit",
        "saldoCuotas.intro %@", "saldoCuotas.section.howMuch", "saldoCuotas.amount", "saldoCuotas.amount.footer %@",
        "saldoCuotas.installments", "saldoCuotas.installment",
        "saldoCuotas.installment.footer", "saldoCuotas.next", "saldoCuotas.next.footer %1$@ %2$@",
        "saldoCuotas.next.noCardDates", "saldoCuotas.result.title", "saldoCuotas.result.initial",
        "saldoCuotas.result.installments", "saldoCuotas.result.total", "saldoCuotas.result.footer",
        "saldoCuotas.error.noAmount", "saldoCuotas.error.tooMuch %@", "saldoCuotas.undo", "saldoCuotas.undo.title",
        "saldoCuotas.undo.message",
    ]
}
