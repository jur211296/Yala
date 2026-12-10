//
//  ConciliadorLogicaTests.swift
//  YalaTests
//
//  Las reglas alrededor del motor del conciliador de 2.4: el mes que se ofrece, quién ve la fila, el regalo sin Pro
//  (P2), qué pantalla sale tras leer y cuándo se ofrece el ajuste. Cada caso nombra el mutante que lo pone en rojo.
//

import Foundation
import Testing

@testable import Yala

struct ConciliadorLogicaTests {

    private static let calendario: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Lima") ?? .current
        return c
    }()

    /// El «ahora» fijo: 9 de diciembre de 2026 a mediodía en Lima.
    private static let ahora = calendario.date(from: DateComponents(year: 2026, month: 12, day: 9, hour: 12))
        ?? .distantPast

    private static func componentes(_ fecha: Date) -> DateComponents {
        calendario.dateComponents([.year, .month, .day, .hour, .minute, .second], from: fecha)
    }

    // MARK: - El mes

    /// Mutante: `mesPorDefecto` devuelve el mes en curso → diciembre.
    @Test func elMesPorDefectoEsElAnterior() {
        let mes = ConciliadorLogica.mesPorDefecto(ahora: Self.ahora, calendar: Self.calendario)
        let inicio = Self.componentes(mes.start), fin = Self.componentes(mes.end)
        #expect(inicio.month == 11 && inicio.day == 1 && inicio.hour == 0)
        #expect(fin.month == 11 && fin.day == 30 && fin.hour == 23 && fin.minute == 59 && fin.second == 59)
    }

    /// El 1 de diciembre a las 00:00 no es de noviembre. Mutante: sin el segundo de menos → `contains` da `true`.
    @Test func elDiaUnoDelMesSiguienteNoEntra() {
        let mes = ConciliadorLogica.mesPorDefecto(ahora: Self.ahora, calendar: Self.calendario)
        let uno = Self.calendario.date(from: DateComponents(year: 2026, month: 12, day: 1)) ?? .distantPast
        #expect(!mes.contains(uno))
    }

    /// Mutante: `0...11` → 12 meses, o empezar en el anterior.
    @Test func seElige13MesesDelMasReciente() throws {
        let meses = ConciliadorLogica.mesesElegibles(ahora: Self.ahora, calendar: Self.calendario)
        try #require(meses.count == 13)
        #expect(Self.componentes(meses[0].start).month == 12)
        #expect(Self.componentes(meses[12].start).year == 2025)
        #expect(Self.componentes(meses[12].start).month == 12)
    }

    /// El ajuste cae dentro del mes aunque el teléfono cambie de huso. Mutante: fecha = `mes.end` (23:59:59).
    @Test func elAjusteEsElUltimoDiaAMediodia() {
        let mes = ConciliadorLogica.mesPorDefecto(ahora: Self.ahora, calendar: Self.calendario)
        let fecha = ConciliadorLogica.fechaDelAjuste(mes, calendar: Self.calendario)
        let c = Self.componentes(fecha)
        #expect(c.day == 30 && c.hour == 12)
        #expect(mes.contains(fecha))
    }

    // MARK: - Quién ve la fila

    @Test(arguments: [
        (false, false, false, true),
        (true, false, false, false),
        (false, true, false, false),
        (false, false, true, false),
    ])
    func quienVeLaFila(_ sistema: Bool, _ tarjeta: Bool, _ archivada: Bool, _ ve: Bool) {
        #expect(ConciliadorLogica.ofreceConciliar(esCuentaDeSistema: sistema, esTarjetaDeCredito: tarjeta,
                                                  archivada: archivada) == ve)
    }

    // MARK: - Pro (P2)

    /// Mutante: ignorar `regaloUsado` → siempre regalo.
    @Test func elRegaloSoloUnaVez() {
        #expect(ConciliadorLogica.acceso(isPro: true, regaloUsado: true) == .libre)
        #expect(ConciliadorLogica.acceso(isPro: false, regaloUsado: false) == .regalo)
        #expect(ConciliadorLogica.acceso(isPro: false, regaloUsado: true) == .oferta)
    }

    /// Un archivo que no se pudo leer no gasta el regalo. Mutante: `gastaElRegalo` siempre `true`.
    @Test func unFalloNoGastaElRegalo() {
        #expect(ConciliadorLogica.gastaElRegalo(.completo(registros: 3)))
        #expect(ConciliadorLogica.gastaElRegalo(.parcial(registros: 2, leidas: [1], fallidas: [2])))
        #expect(!ConciliadorLogica.gastaElRegalo(.nada))
        #expect(!ConciliadorLogica.gastaElRegalo(.fallo(.unreadableFile)))
    }

    // MARK: - Qué pantalla sale

    private static func resultado(coinciden: Int = 0, faltan: Int = 0, soloEnYala: Int = 0,
                                  saldoBanco: Double = 0, saldoYala: Double = 0) -> ConciliadorMotor.Resultado {
        let f = Date(timeIntervalSince1970: 0)
        var r = ConciliadorMotor.Resultado()
        r.coinciden = (0..<coinciden).map {
            .init(banco: .init(id: $0, fecha: f, monto: -1, nombre: "A", crudo: "A", moneda: nil),
                  yala: .init(id: "y\($0)", fecha: f, monto: -1, nombre: "A"), otroNombre: false)
        }
        r.faltan = (0..<faltan).map { .init(id: 100 + $0, fecha: f, monto: -1, nombre: "B", crudo: "B", moneda: nil) }
        r.soloEnYala = (0..<soloEnYala).map { .init(id: "s\($0)", fecha: f, monto: -1, nombre: "C") }
        r.saldoBanco = saldoBanco
        r.saldoYala = saldoYala
        return r
    }

    private static func pantalla(_ desenlace: Importar24Logica.Desenlace, moneda: String? = nil,
                                 _ r: ConciliadorMotor.Resultado?, seguir: Bool = false,
                                 acepta: Bool = false, lista: Bool = false) -> ConciliadorLogica.Pantalla {
        ConciliadorLogica.pantalla(desenlace: desenlace, monedaDocumento: moneda, monedaCuenta: "PEN", resultado: r,
                                   seguirConLoLeido: seguir, aceptaLaCuenta: acepta, verLaLista: lista)
    }

    @Test func losEstadosRaros() {
        #expect(Self.pantalla(.fallo(.noConnection), nil) == .nadaLeido(.noConnection))
        #expect(Self.pantalla(.nada, nil) == .nadaLeido(nil))
        // Mutante: no parar en «páginas fallidas» → resultado.
        #expect(Self.pantalla(.parcial(registros: 4, leidas: [1], fallidas: [2]), Self.resultado(faltan: 4))
                == .paginasFallidas(leidas: [1], fallidas: [2], registros: 4))
        #expect(Self.pantalla(.parcial(registros: 4, leidas: [1], fallidas: [2]), Self.resultado(coinciden: 1, faltan: 3),
                              seguir: true) == .resultado)
        // Mutante: comparar la moneda sin mayúsculas → «otra cuenta» con «pen».
        #expect(Self.pantalla(.completo(registros: 2), moneda: "usd", Self.resultado(faltan: 2))
                == .otraCuenta(monedaDocumento: "USD"))
        #expect(Self.pantalla(.completo(registros: 2), moneda: "pen", Self.resultado(coinciden: 1, faltan: 1))
                == .resultado)
        #expect(Self.pantalla(.completo(registros: 2), moneda: "USD", Self.resultado(coinciden: 1, faltan: 1),
                              acepta: true) == .resultado)
    }

    @Test func vacioCuadraYResultado() {
        // Todo lo del banco falta y Yala no tiene nada del mes: vacío. Mutante: sin la rama → resultado.
        #expect(Self.pantalla(.completo(registros: 3), Self.resultado(faltan: 3)) == .vacio)
        // «Elegir categorías» abre la lista. Mutante: ignorar `verLaLista` → se queda en vacío sin salida.
        #expect(Self.pantalla(.completo(registros: 3), Self.resultado(faltan: 3), lista: true) == .resultado)
        // Nada comparado (todo era de otro mes): nada leído.
        #expect(Self.pantalla(.completo(registros: 3), Self.resultado()) == .nadaLeido(nil))
        #expect(Self.pantalla(.completo(registros: 2), Self.resultado(coinciden: 2, saldoBanco: 10, saldoYala: 10))
                == .cuadra)
        // Mutante: `cuadraSinCambios` sin mirar el saldo → cuadra.
        #expect(Self.pantalla(.completo(registros: 2), Self.resultado(coinciden: 2, saldoBanco: 10, saldoYala: 12))
                == .resultado)
        #expect(Self.pantalla(.completo(registros: 3), Self.resultado(coinciden: 2, faltan: 1)) == .resultado)
    }

    // MARK: - Por día y el ajuste

    @Test func faltasAgrupadasPorDia() {
        let d = { (dia: Int, hora: Int) in
            Self.calendario.date(from: DateComponents(year: 2026, month: 11, day: dia, hour: hora)) ?? .distantPast
        }
        let filas: [ConciliadorMotor.FilaBanco] = [
            .init(id: 1, fecha: d(14, 20), monto: -16.20, nombre: "Taxi", crudo: "TAXI", moneda: nil),
            .init(id: 2, fecha: d(5, 9), monto: -10, nombre: "Pan", crudo: "PAN", moneda: nil),
            .init(id: 3, fecha: d(14, 8), monto: -38.50, nombre: "Delivery", crudo: "DELIVERY", moneda: nil),
        ]
        let dias = ConciliadorLogica.faltasPorDia(filas, calendar: Self.calendario)
        #expect(dias.map { Self.componentes($0.fecha).day } == [5, 14])
        #expect(dias.last?.filas.map(\.id).sorted() == [1, 3])
        #expect(abs((dias.last?.total ?? 0) - -54.70) < 0.001)
    }

    /// Mutante: ofrecer el ajuste también con «A la Bandeja».
    @Test func elAjusteSoloAlRegistrarYSinCuadrar() {
        #expect(ConciliadorLogica.ofreceAjuste(saldoFinal: 100, saldoBanco: 90, destino: .registrar))
        #expect(!ConciliadorLogica.ofreceAjuste(saldoFinal: 100, saldoBanco: 90, destino: .bandeja))
        #expect(!ConciliadorLogica.ofreceAjuste(saldoFinal: 100, saldoBanco: 100.004, destino: .registrar))
    }
}
