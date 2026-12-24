//
//  TablaDeCuotasLecturaTests.swift
//  YalaTests
//
//  La tabla de compras en cuotas del estado de cuenta, leída (YAL-715): sus campos, sin mezclarse con los movimientos, y la
//  respuesta de siempre cuando no viene. Datos inventados.
//

import Foundation
import Testing
import UIKit

@testable import Yala

@MainActor
struct TablaDeCuotasLecturaTests {

    private static let calendario: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Lima") ?? .current
        return c
    }()

    private static func dia(_ y: Int, _ m: Int, _ d: Int) -> Date {
        calendario.date(from: DateComponents(year: y, month: m, day: d)) ?? .distantPast
    }

    private static func leer(_ json: String) throws -> VisionResponse {
        try JSONDecoder().decode(VisionResponse.self, from: Data(json.utf8))
    }

    private static let conTabla = """
    {"imageType":"list","confidence":{"overall":1,"imageType":1},
     "transactions":[{"amount":-32.8,"date":"2026-11-01","merchant":"Farmacia San Juan","note":null,"currency":"PEN"}],
     "installments":[{"purchaseDate":"2026-09-14","merchant":"Electro Andina","originalAmount":2400,"current":3,"total":12,
       "principal":182.6,"interest":51.74,"monthlyAmount":234.34,"currency":null,"merchantKind":"electronics"}]}
    """

    // MARK: - La respuesta

    @Test("La tabla se lee con todos sus campos, aparte de los movimientos")
    func camposDeLaTabla() throws {
        let r = try Self.leer(Self.conTabla)
        #expect(r.transactions.map(\.amount) == [-32.8])
        #expect(r.installments == [VisionInstallment(
            purchaseDate: "2026-09-14", merchant: "Electro Andina", originalAmount: 2_400, current: 3, total: 12,
            principal: 182.6, interest: 51.74, monthlyAmount: 234.34, currency: nil, merchantKind: "electronics")])
    }

    @Test("Sin el campo, en null o ilegible, la página se lee como antes", arguments: [
        "", #","installments":null"#, #","installments":[]"#, #","installments":"no hay""#,
    ])
    func sinTabla(_ resto: String) throws {
        let r = try Self.leer(#"{"imageType":"list","confidence":{"overall":1,"imageType":1},"transactions":[{"amount":-5}]\#(resto)}"#)
        #expect(r.transactions.count == 1)
        #expect(r.installments.isEmpty)
    }

    @Test("Una celda rara no tumba la fila ni la página")
    func celdaRara() throws {
        let r = try Self.leer(#"""
        {"imageType":"list","confidence":{"overall":1,"imageType":1},"transactions":[],
         "installments":[{"merchant":"Muebles Nogal","current":"dos","total":6,"monthlyAmount":150}]}
        """#)
        #expect(r.installments.first?.current == nil)
        #expect(r.installments.first?.total == 6)
        #expect(r.installments.first?.importeDelMes == 150)
    }

    @Test("Lo que se cobra este mes: la columna; capital más interés si no está; y la suma si la columna es solo el capital")
    func importeDelMes() {
        #expect(VisionInstallment(monthlyAmount: 234.34).importeDelMes == 234.34)
        #expect(VisionInstallment(principal: 180, interest: 50).importeDelMes == 230)
        #expect(VisionInstallment(principal: 180, interest: 50, monthlyAmount: 180).importeDelMes == 230)
        #expect(VisionInstallment(principal: 180, monthlyAmount: 180).importeDelMes == 180)
        #expect(VisionInstallment(originalAmount: 900).importeDelMes == nil)
    }

    // MARK: - El lector

    private func lector(_ paginas: [String]) async -> EstadoDeCuentaLector {
        let imagen = UIGraphicsImageRenderer(size: CGSize(width: 20, height: 20)).image { _ in }
        let lector = EstadoDeCuentaLector(leer: { _, numero in try Self.leer(paginas[numero - 1]) }, isConnected: { true })
        _ = lector.abrirImagenes(paginas.map { _ in imagen.pngData() ?? Data() })
        await lector.leer()
        return lector
    }

    // Mutante: contar solo los movimientos deja la página en «vacía» y se pierde la tabla.
    @Test("Una página con solo la tabla cuenta como leída, y sus cuotas heredan la moneda del documento")
    func paginaSoloConTabla() async {
        let soloTabla = #"""
        {"imageType":"unknown","confidence":{"overall":1,"imageType":1},"transactions":[],
         "installments":[{"merchant":"Muebles Nogal","current":2,"total":6,"monthlyAmount":150}]}
        """#
        let l = await lector([Self.conTabla, soloTabla])
        #expect(l.paginas.map(\.estado) == [.leida(registros: 2), .leida(registros: 1)])
        #expect(l.cuotas.map(\.merchant) == ["Electro Andina", "Muebles Nogal"])
        #expect(l.cuotas.map(\.currency) == ["PEN", "PEN"])
    }

    // MARK: - Juntarla con los movimientos

    private static func movimiento(_ monto: Double, _ nombre: String, nota: String? = nil) -> VisionTransaction {
        VisionTransaction(amount: monto, date: "2026-11-20", merchant: nombre, note: nota, currency: "PEN")
    }

    @Test("La cuota que el banco lista también entre los movimientos entra una sola vez")
    func sinRepetir() {
        let cuotas = [VisionInstallment(merchant: "ELECTRO ANDINA", current: 3, total: 12, principal: 182.6, interest: 51.74,
                                        monthlyAmount: 234.34),
                      VisionInstallment(merchant: "MUEBLES NOGAL", current: 2, total: 6, monthlyAmount: 150)]
        let union = ConciliadorTarjeta.unir(cuotas, con: [
            Self.movimiento(-32.8, "Farmacia San Juan"),
            Self.movimiento(-234.34, "Compra tienda", nota: "CUOTA 03/12"),
            Self.movimiento(-150, "Muebles Nogal", nota: "CUOTA 05/06"),
            Self.movimiento(-150, "Otra tienda"),
            Self.movimiento(-150, "Muebles Nogal"),
        ])
        #expect(union.repetidos == [1, 4])
        #expect(union.cuotas.map(\.importe) == [234.34, 150])
    }

    @Test("Si entre los movimientos va solo el capital, la cuota entra por el capital: el interés es otra fila")
    func soloElCapital() {
        let cuota = VisionInstallment(merchant: "ELECTRO ANDINA", current: 3, total: 12, principal: 182.6, interest: 51.74,
                                      monthlyAmount: 234.34)
        let union = ConciliadorTarjeta.unir([cuota], con: [Self.movimiento(-182.6, "Electro Andina"),
                                                           Self.movimiento(-51.74, "Intereses")])
        #expect(union.repetidos == [0])
        #expect(union.cuotas.map(\.importe) == [182.6])
    }

    @Test("La misma cuota con un cargo de más en los movimientos entra una vez; con otro «k/n» o mucho más cara, no se juntan")
    func conUnCargoDeMas() {
        let cuota = VisionInstallment(merchant: "ELECTRO ANDINA", current: 3, total: 12, monthlyAmount: 234.34)
        let union = ConciliadorTarjeta.unir([cuota], con: [Self.movimiento(-236, "Electro Andina", nota: "CUOTA 03/12")])
        #expect(union.repetidos == [0] && union.cuotas.map(\.importe) == [236])
        for otro in [Self.movimiento(-236, "Electro Andina", nota: "CUOTA 04/12"), Self.movimiento(-300, "Electro Andina", nota: "CUOTA 03/12"),
                     Self.movimiento(-236, "Electro Andina")] {
            #expect(ConciliadorTarjeta.unir([cuota], con: [otro]).repetidos.isEmpty)
        }
    }

    // MARK: - Las fechas

    private static let ciclo = ConciliadorTarjeta.periodo(que: dia(2026, 11, 1), statementDay: 20, paymentDay: 10,
                                                          calendar: calendario)

    @Test("Las filas de la tabla entran el último día del ciclo, salvo que el documento sea de otro mes")
    func diaDeLasCuotas() {
        #expect(ConciliadorTarjeta.diaDeLasCuotas(Self.ciclo, movimientos: [Self.dia(2026, 11, 1)], calendar: Self.calendario)
                == Self.dia(2026, 11, 20))
        #expect(ConciliadorTarjeta.diaDeLasCuotas(Self.ciclo, movimientos: [], calendar: Self.calendario) == Self.dia(2026, 11, 20))
        let deOtroMes = ConciliadorTarjeta.diaDeLasCuotas(Self.ciclo, movimientos: [Self.dia(2026, 9, 25), Self.dia(2026, 10, 2)],
                                                          calendar: Self.calendario)
        #expect(!Self.ciclo.contains(deOtroMes))
    }

    @Test("«CUOTA 03/12» fechada el día de la compra es la de este ciclo solo si los meses dan ese número")
    func cuotaConFechaDeCompra() {
        func leer(_ fecha: Date, _ nota: String, dia: Date? = nil) -> ConciliadorTarjeta.CuotaDelBanco? {
            ConciliadorTarjeta.cuotaConFechaDeCompra(Self.movimiento(-100, "Muebles Nogal", nota: nota), fecha: fecha,
                                                     periodo: Self.ciclo, dia: dia ?? Self.dia(2026, 11, 20), calendar: Self.calendario)
        }
        let cuota = leer(Self.dia(2026, 9, 14), "CUOTA 03/12")
        #expect(cuota?.numero == 3 && cuota?.de == 12 && cuota?.delMes == 100)
        #expect(cuota?.fechaCompra == Self.dia(2026, 9, 14))
        #expect(leer(Self.dia(2026, 3, 14), "CUOTA 03/12") == nil)
        #expect(leer(Self.dia(2026, 11, 2), "CUOTA 03/12") == nil)
        #expect(leer(Self.dia(2026, 9, 14), "COMPRA") == nil)
        #expect(leer(Self.dia(2026, 9, 14), "CUOTA 03/12", dia: Self.dia(2026, 10, 2)) == nil)
    }
}
