//
//  LoteCincoDetallesChicosTests.swift
//  YalaTests
//
//  YAL-773: la marca «≈» de los pagos de monto variable y sus totales, el ancho de dos botones juntos, el mes en la
//  cabecera de la conciliación con letra grande y el orden de un comercio partido en dos líneas en un PDF.
//

import Foundation
import SwiftData
import Testing
import UIKit

@testable import Yala

@MainActor
@Suite(.serialized)
struct PagosVariablesMarcaTests {

    private typealias L = ScheduledPaymentCalendarLogic

    private func resumen(variable: Bool, ingreso: Bool = false, pagado: Double? = nil) throws -> ScheduledPaymentSummary {
        let context = try makeTestContext()
        let pago = ScheduledPayment(
            name: "PRUEBA Internet", amount: 90, currencyCode: "PEN",
            transactionType: ingreso ? "income" : "expense", nextDueDate: .now, isVariableAmount: variable)
        context.insert(pago)
        var resumen = ScheduledPaymentSummary(
            payment: pago, dueDate: .now, dueStatus: .upcoming, daysUntilDue: 3, icon: "wifi", color: "#5457E8")
        resumen.paidAmount = pagado
        resumen.isPaidForMonth = pagado != nil
        return resumen
    }

    private func texto(_ resumen: ScheduledPaymentSummary, soloGastos: Bool = false) -> String {
        ScheduledPaymentRowView.amountText(
            resumen, appPreferences: AppPreferences(defaults: makeIsolatedDefaults(prefix: "pagos-variables")),
            isExpensesOnlyMode: soloGastos)
    }

    // Mutante: `prefix + currency(…, isEstimate:)`, como estaba → «-≈ S/ 90.00».
    @Test("La marca va delante del signo")
    func marcaDelanteDelSigno() throws {
        #expect(try texto(resumen(variable: true)).hasPrefix("≈ -"))
        #expect(try texto(resumen(variable: true, ingreso: true)).hasPrefix("≈ +"))
        let sinSigno = try texto(resumen(variable: true), soloGastos: true)
        #expect(sinSigno.hasPrefix("≈ ") && !sinSigno.contains("-"))
    }

    @Test("Un monto fijo, o uno variable que ya se pagó, va sin marca")
    func sinMarca() throws {
        #expect(try texto(resumen(variable: false)).hasPrefix("-"))
        #expect(try !texto(resumen(variable: true, pagado: 84.30)).contains("≈"))
    }

    private static func item(
        _ monto: Double = 90, estimado: Bool = true, ingreso: Bool = false, activo: Bool = true,
        pagado: Bool = false, saltado: Bool = false, vencido: Bool = false
    ) -> L.MonthItem {
        L.MonthItem(amount: monto, currencyCode: "PEN", isIncome: ingreso, isActive: activo, isPaid: pagado,
                    isSkipped: saltado, isOverdue: vencido, isEstimate: estimado)
    }

    @Test("Lleva «≈» el total que suma un estimado, y solo ese")
    func totales() {
        let porPagar = L.monthEstimates([Self.item(), Self.item(estimado: false, vencido: true)])
        #expect(porPagar == L.MonthEstimates(paid: false, toPay: true, overdue: false))
        #expect(porPagar.pending && porPagar.total)
        let vencido = L.monthEstimates([Self.item(vencido: true), Self.item(estimado: false)])
        #expect(vencido == L.MonthEstimates(paid: false, toPay: false, overdue: true))
        #expect(vencido.pending)
        let fijos = L.monthEstimates([Self.item(estimado: false), Self.item(estimado: false, pagado: true)])
        #expect(!fijos.pending && !fijos.total)
    }

    // Mutante: mirar `isEstimate` sin `counts` → «≈» por un pago que el total no suma.
    @Test("Lo que el total no suma no lo marca: ingresos, saltados y pausados")
    func loQueNoCuenta() {
        let marcas = L.monthEstimates([
            Self.item(ingreso: true), Self.item(saltado: true), Self.item(activo: false), Self.item(0),
        ])
        #expect(marcas == L.MonthEstimates())
    }
}

@MainActor
struct FilaDeBotonesTests {

    private func anchos(_ ideales: [CGFloat], _ total: CGFloat) -> [CGFloat] {
        FilaDeBotones.anchos(ideales: ideales, total: total, spacing: 10, aire: 12)
    }

    @Test("Con sitio, partes iguales")
    func iguales() {
        #expect(anchos([80, 120], 310) == [150, 150])
    }

    // Mutante: `HStack` → 150 y 150, con el texto de 140 a 5 pt de cada borde.
    @Test("El que no cabe con aire toma lo que necesita y el otro cede")
    func cede() {
        #expect(anchos([80, 140], 310) == [136, 164])
        #expect(anchos([140, 80], 310) == [164, 136])
    }

    @Test("Si ni así caben, partes iguales: el texto pasa a dos líneas")
    func noCaben() {
        #expect(anchos([150, 140], 310) == [150, 150])
        #expect(anchos([], 310).isEmpty)
    }
}

@MainActor
struct MesEnLaCabeceraTests {

    @Test("Con letra grande la barra dice «Mes» y el mes va entero en la cabecera")
    func titulo() {
        let noviembre = Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 5)) ?? .distantPast
        let mes = ConciliadorLogica.mes(de: noviembre)
        #expect(ConciliadorTexto.tituloDelResultado(mes, enLaCabecera: true) == ConciliadorTexto.mes)
        #expect(ConciliadorTexto.tituloDelResultado(mes) == ConciliadorTexto.mesTitulo(mes))
        #expect(ConciliadorTexto.mesTitulo(mes) != ConciliadorTexto.mes)
    }
}

/// Estados de cuenta INVENTADOS con la descripción partida en dos líneas dentro de su celda, y la fecha y el importe
/// centrados entre las dos, como los pinta una tabla HTML impresa a PDF.
@MainActor
struct ComercioPartidoEnElPDFTests {

    private struct Fila { let fecha: String; let lineas: [String]; let importe: String }

    private let filas = [
        Fila(fecha: "21NOV", lineas: ["WONG SAN ISIDRO LIMA"], importe: "184.30"),
        Fila(fecha: "25NOV", lineas: ["CORP PERUANA DE", "RESTAURANTES SAC"], importe: "96.00"),
        Fila(fecha: "14SEP", lineas: ["ELECTRO ANDINA", "SURCO"], importe: "2,400.00"),
        Fila(fecha: "28NOV", lineas: ["NETFLIX.COM"], importe: "44.90"),
    ]

    private func lineas(importeEn columna: CGFloat, interlineado alto: CGFloat) throws -> [String] {
        let pdf = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 595, height: 842)).pdfData { contexto in
            contexto.beginPage()
            let letra: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 10), .foregroundColor: UIColor.black]
            for (indice, fila) in filas.enumerated() {
                let y = 60 + CGFloat(indice) * 40
                fila.fecha.draw(at: CGPoint(x: 40, y: y), withAttributes: letra)
                let arriba = y - alto * CGFloat(fila.lineas.count - 1) / 2
                for (n, linea) in fila.lineas.enumerated() {
                    linea.draw(at: CGPoint(x: 110, y: arriba + CGFloat(n) * alto), withAttributes: letra)
                }
                fila.importe.draw(at: CGPoint(x: columna, y: y), withAttributes: letra)
            }
        }
        let texto = try #require(PDFPageImport.digitalTexts(of: pdf, password: nil, count: 1).first ?? nil)
        return texto.split(separator: "\n").map(String.init)
    }

    // Mutante: ordenar la fila solo por `minX`, como estaba → «CORP RESTAURANTES PERUANA SAC DE».
    @Test("Un comercio partido en dos líneas sale en su orden, con su importe en la misma fila", arguments: [9, 12, 14])
    func enSuOrden(interlineado: CGFloat) throws {
        let lineas = try lineas(importeEn: 420, interlineado: interlineado)
        #expect(lineas.count == filas.count, "\(lineas)")
        for fila in filas {
            let nombre = fila.lineas.joined(separator: " ")
            #expect(lineas.contains { $0.contains(nombre) && $0.contains(fila.importe) && $0.contains(fila.fecha) },
                    "\(nombre): \(lineas)")
        }
    }

    // Mutante: juntar siempre las dos líneas → el importe se corre de columna, y un cargo se leería como abono.
    @Test("Si el nombre seguido no cabe antes del importe, lo que sobra va debajo y el importe no se mueve",
          arguments: [9, 12, 14])
    func sinSitio(interlineado: CGFloat) throws {
        let lineas = try lineas(importeEn: 235, interlineado: interlineado)
        let corta = try #require(lineas.first { $0.contains("NETFLIX") })
        let partida = try #require(lineas.firstIndex { $0.contains("CORP PERUANA DE") })
        func columna(_ importe: String, _ linea: String) throws -> Int {
            linea.distance(from: linea.startIndex, to: try #require(linea.range(of: importe)).lowerBound)
        }
        #expect(abs(try columna("96.00", lineas[partida]) - columna("44.90", corta)) <= 1, "\(lineas)")
        #expect(lineas[partida + 1].trimmingCharacters(in: .whitespaces) == "RESTAURANTES SAC", "\(lineas)")
    }
}
