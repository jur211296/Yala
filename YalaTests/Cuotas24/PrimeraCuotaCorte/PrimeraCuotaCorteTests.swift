//
//  PrimeraCuotaCorteTests.swift
//  YalaTests
//
//  Decisión 4A de Jürgen (11-dic-2026, card YAL-385): bajo «Primera cuota» el editor dice en qué corte entra la compra y
//  qué día se paga, también con intereses. La frase sale de `CompraEnCuotasLogic.primeraCuota`, que usa el mismo cálculo
//  de siempre (`primerPagoPorDefecto` / `primerPagoAlPasarACuotas`): estos casos fijan que la frase nombra ese cálculo y
//  no otro. Los datos del artifact: BCP Crédito con corte el 10 y pago el 5, compra del 11 dic 2026.
//  Calendario de Lima y fechas fijas: nada lee el reloj.
//

import Foundation
import Testing

@testable import Yala

@Suite("Cuotas 2.4 · la primera cuota dice el corte y el día de pago")
struct PrimeraCuotaCorteTests {

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Lima")!
        return calendar
    }

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }

    private func primera(compra: Date, hoy: Date? = nil, corte: Int?, pago: Int?,
                         gracia: Int = 0) -> CompraEnCuotasLogic.PrimeraCuota {
        CompraEnCuotasLogic.primeraCuota(fechaCompra: compra, hoy: hoy, statementDay: corte, paymentDay: pago,
                                         mesesDeGracia: gracia, calendar: calendar)
    }

    // MARK: - Con corte y pago

    /// «Entra en tu corte del 10 ene · la pagas el 5 feb.» Febrero es correcto: el corte del 10 dic ya pasó.
    @Test func conDias_entraEnElCorteSiguienteYSePagaEnFebrero() {
        let p = primera(compra: date(2026, 12, 11, 15), corte: 10, pago: 5)
        #expect(p.pago == date(2027, 2, 5))
        #expect(p.frase == .corte(corte: date(2027, 1, 10), pago: date(2027, 2, 5), mesesDeGracia: 0))
        #expect(!p.frase.ofrecePonerFechas)
    }

    /// La frase nombra el mismo pago que el cálculo de siempre: no hay regla nueva.
    @Test func conDias_elPagoEsElDelCalculoDeSiempre() {
        let compra = date(2026, 12, 11, 15)
        #expect(primera(compra: compra, corte: 10, pago: 5).pago
                == CompraEnCuotasLogic.primerPagoPorDefecto(fechaCompra: compra, statementDay: 10, paymentDay: 5,
                                                            calendar: calendar))
    }

    /// Una compra del mismo día de corte entra en ese corte.
    @Test func compraElDiaDelCorte_entraEnEseCorte() {
        let p = primera(compra: date(2026, 12, 10, 20), corte: 10, pago: 5)
        #expect(p.frase == .corte(corte: date(2026, 12, 10), pago: date(2027, 1, 5), mesesDeGracia: 0))
    }

    /// «Entra en tu corte del 10 ene · con 1 mes de gracia, la pagas el 5 mar.» El corte no se mueve con la gracia.
    @Test func conGracia_elCorteSeQuedaYElPagoSeCorreUnMes() {
        let p = primera(compra: date(2026, 12, 11, 15), corte: 10, pago: 5, gracia: 1)
        #expect(p.pago == date(2027, 3, 5))
        #expect(p.frase == .corte(corte: date(2027, 1, 10), pago: date(2027, 3, 5), mesesDeGracia: 1))
    }

    // MARK: - Pasada a cuotas después de cerrar el corte

    /// Compra del 5 dic, corte del 10 dic ya cerrado, pasada a cuotas el 11 dic: el banco factura desde el corte del
    /// 10 ene. «La compra del 5 dic entró en tu corte del 10 dic, que ya cerró. Las cuotas empiezan en tu corte del
    /// 10 ene · la pagas el 5 feb.»
    @Test func pasadaACuotasTrasElCorte_diceQueElCorteYaCerro() {
        let p = primera(compra: date(2026, 12, 5, 12), hoy: date(2026, 12, 11, 9), corte: 10, pago: 5)
        #expect(p.pago == date(2027, 2, 5))
        #expect(p.frase == .corteYaCerrado(compra: date(2026, 12, 5), corteDeLaCompra: date(2026, 12, 10),
                                           corte: date(2027, 1, 10), pago: date(2027, 2, 5)))
    }

    /// Pasada a cuotas antes de que cierre el corte de la compra: nada saltó, la frase es la normal.
    @Test func pasadaACuotasAntesDelCorte_esLaFraseNormal() {
        let p = primera(compra: date(2026, 12, 5, 12), hoy: date(2026, 12, 8, 9), corte: 10, pago: 5)
        #expect(p.frase == .corte(corte: date(2026, 12, 10), pago: date(2027, 1, 5), mesesDeGracia: 0))
    }

    // MARK: - Solo día de pago

    /// «La pagas el 5 ene. Sin día de corte, contamos desde el día siguiente a la compra.»
    @Test func soloPago_esElPrimerDiaDePagoTrasLaCompra() {
        let p = primera(compra: date(2026, 12, 11, 15), corte: nil, pago: 5)
        #expect(p.pago == date(2027, 1, 5))
        #expect(p.frase == .soloPago(pago: date(2027, 1, 5), desdeHoy: false, mesesDeGracia: 0))
        #expect(!p.frase.ofrecePonerFechas)
    }

    @Test func soloPago_pasadaACuotasTrasUnDiaDePago_cuentaDesdeHoy() {
        let p = primera(compra: date(2026, 12, 2, 15), hoy: date(2026, 12, 11, 9), corte: nil, pago: 5)
        #expect(p.frase == .soloPago(pago: date(2027, 1, 5), desdeHoy: true, mesesDeGracia: 0))
    }

    // MARK: - Sin fechas

    /// «Tu tarjeta no tiene fechas. Contamos un mes desde la compra: 11 ene.» y el botón para ponerlas.
    @Test func sinDias_cuentaUnMesDesdeLaCompraYOfrecePonerLasFechas() {
        let p = primera(compra: date(2026, 12, 11, 15), corte: nil, pago: nil)
        #expect(p.pago == date(2027, 1, 11))
        #expect(p.frase == .sinFechas(cuenta: date(2027, 1, 11), desdeHoy: false, pago: date(2027, 1, 11),
                                      mesesDeGracia: 0))
        #expect(p.frase.ofrecePonerFechas)
    }

    /// Sin fechas y con gracia: la fecha contada no cambia; el pago, sí.
    @Test func sinDias_conGracia_separaLoContadoDelPago() {
        let p = primera(compra: date(2026, 12, 11, 15), corte: nil, pago: nil, gracia: 2)
        #expect(p.frase == .sinFechas(cuenta: date(2027, 1, 11), desdeHoy: false, pago: date(2027, 3, 11),
                                      mesesDeGracia: 2))
    }

    /// Solo día de corte (sin pago) no tiene ciclo: es «sin fechas», como en el cálculo.
    @Test func soloCorte_esSinFechas() {
        let p = primera(compra: date(2026, 12, 11, 15), corte: 10, pago: nil)
        #expect(p.frase.ofrecePonerFechas)
    }

    // MARK: - Los textos, en los 16 idiomas

    private static let clavesNuevas = [
        "cuotas.primera.corte %1$@ %2$@", "cuotas.primera.corteGracia1 %1$@ %2$@",
        "cuotas.primera.corteGracia %1$@ %2$d %3$@", "cuotas.primera.corteCerrado %1$@ %2$@ %3$@ %4$@",
        "cuotas.primera.soloPago %@", "cuotas.primera.soloPagoHoy %@", "cuotas.primera.sinCorte",
        "cuotas.primera.sinCorteHoy", "cuotas.primera.sinFechas %@", "cuotas.primera.sinFechasHoy %@",
        "cuotas.primera.gracia1 %@", "cuotas.primera.gracia %1$d %2$@", "cuotas.primera.setDates",
        "cuotas.record.count %d",
    ]

    private static let idiomas = ["de", "en", "en-GB", "es", "es-419", "es-AR", "es-ES", "fr", "it", "ja", "nl", "pl",
                                  "pt", "pt-BR", "pt-PT", "zh-Hans"]

    private static func tabla(_ idioma: String) -> [String: String]? {
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let url = raiz.appendingPathComponent("Yala/Resources/\(idioma).lproj/Cuotas24.strings")
        return NSDictionary(contentsOf: url) as? [String: String]
    }

    private static func especificadores(_ texto: String) throws -> [String] {
        let patron = try NSRegularExpression(pattern: "%(\\d\\$)?[@d]")
        let rango = NSRange(texto.startIndex..., in: texto)
        return patron.matches(in: texto, range: rango).compactMap {
            Range($0.range, in: texto).map { String(texto[$0]) }
        }.sorted()
    }

    @Test(arguments: idiomas)
    func cadaIdioma_tieneLasClavesConSusHuecos(idioma: String) throws {
        let tabla = try #require(Self.tabla(idioma), "No se pudo leer Cuotas24.strings de \(idioma).")
        for clave in Self.clavesNuevas {
            let valor = try #require(tabla[clave], "Falta «\(clave)» en \(idioma).")
            let enLaClave = try Self.especificadores(String(clave.drop { $0 != " " }))
            #expect(!enLaClave.isEmpty || !clave.contains("%"), "La clave «\(clave)» tiene huecos que no se leyeron.")
            #expect(try Self.especificadores(valor) == enLaClave, "«\(clave)» en \(idioma) no lleva los mismos huecos.")
        }
        #expect(tabla["cuotas.editor.firstPaymentFooter %@"] == nil, "El pie viejo sigue en \(idioma).")
    }

    /// La frase en español es la del artifact, palabra por palabra.
    @Test func enEspanol_esLaFraseDelArtifact() throws {
        let tabla = try #require(Self.tabla("es-419"))
        let plantilla = try #require(tabla["cuotas.primera.corte %1$@ %2$@"])
        #expect(String(format: plantilla, "10 ene", "5 feb") == "Entra en tu corte del 10 ene · la pagas el 5 feb.")
        let gracia = try #require(tabla["cuotas.primera.corteGracia1 %1$@ %2$@"])
        #expect(String(format: gracia, "10 ene", "5 mar")
                == "Entra en tu corte del 10 ene · con 1 mes de gracia, la pagas el 5 mar.")
        let sinFechas = try #require(tabla["cuotas.primera.sinFechas %@"])
        #expect(String(format: sinFechas, "11 ene") == "Tu tarjeta no tiene fechas. Contamos un mes desde la compra: 11 ene.")
    }
}
