//
//  LecturaRealDeUnPDFTests.swift
//  YalaTests
//
//  Lee un PDF de estado de cuenta contra el servidor desplegado (staging) y lo empareja, de punta a punta y con la IA de
//  verdad (card YAL-747). No corre en la suite: gasta IA y pide un secreto. Se corre a mano con
//
//    TEST_RUNNER_YALA_DEV_SHARED_SECRET=<secreto de staging> TEST_RUNNER_PDF_ESTADO=<ruta del PDF> \
//      xcodebuild test-without-building … -only-testing:YalaTests/LecturaRealDeUnPDFTests
//
//  y con `PDF_SALIDA=<ruta>` deja lo leído en un texto. El PDF es inventado, con los movimientos de `esperados`: nunca uno
//  real. Los registros de Yala que se siembran son los de una persona que apuntó casi todo.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite(.serialized)
struct LecturaRealDeUnPDFTests {

    private nonisolated static func variable(_ nombre: String) -> String {
        ProcessInfo.processInfo.environment[nombre] ?? ""
    }
    private nonisolated static var sePuede: Bool {
        !variable("YALA_DEV_SHARED_SECRET").isEmpty && !variable("PDF_ESTADO").isEmpty
    }

    private static func dia(_ m: Int, _ d: Int) -> Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: m, day: d, hour: 12)) ?? .distantPast
    }

    /// Lo que trae el PDF: fecha y monto con el signo de Yala.
    private static let esperados: [(Date, Double)] = [
        (dia(11, 21), -184.30), (dia(11, 23), -18.90), (dia(11, 25), -96), (dia(11, 28), -44.90), (dia(11, 30), -150),
        (dia(12, 2), -67.45), (dia(12, 5), 850), (dia(12, 8), -5.99), (dia(12, 12), -212.75), (dia(12, 15), -640),
        (dia(12, 18), -8.50),
    ]

    @Test("Un PDF de estado de cuenta se lee y se empareja contra el servidor desplegado", .enabled(if: sePuede))
    func deVerdad() async throws {
        let permiso = ConciliadorIAServicio.permisoActual
        ConciliadorIAServicio.permisoActual = { .concedido }
        defer { ConciliadorIAServicio.permisoActual = permiso }

        let context = try makeTestContext()
        let visa = Account(name: "PRUEBA Visa", currencyCode: "PEN", colorHex: "#1A1F71", iconName: "creditcard",
                           type: AccountType.creditCard.rawValue)
        visa.creditCardStatementDay = 20
        visa.creditCardPaymentDay = 10
        context.insert(visa)
        let apuntados: [(Date, Double, String)] = [
            (Self.dia(6, 1), -850, "Deuda"), (Self.dia(11, 21), -184.30, "Wong"), (Self.dia(11, 23), -18.90, "Uber"),
            (Self.dia(11, 25), -96, "Almuerzo"), (Self.dia(12, 1), -145, "Gasolina Primax"), (Self.dia(12, 2), -76.45, "Inkafarma"),
            (Self.dia(12, 5), 850, "Pago de la tarjeta"), (Self.dia(12, 10), -35, "Taxi aeropuerto"),
            (Self.dia(12, 15), -640, "Latam"),
        ]
        for (fecha, monto, nota) in apuntados {
            context.insert(TransactionItem(date: fecha, amount: monto, currencyCode: "PEN", note: nota, account: visa,
                                           amountInPreferredCurrency: monto))
        }
        try context.save()

        let modelo = ConciliadorModelo(
            cuenta: visa, mes: ConciliadorTarjeta.periodo(que: Self.dia(12, 1), statementDay: 20, paymentDay: 10), acceso: .libre,
            lectura: EstadoDeCuentaLector.lecturaDeProduccion(monedaPrincipal: "PEN"))
        let datos = try Data(contentsOf: URL(fileURLWithPath: Self.variable("PDF_ESTADO")))
        #expect(modelo.abrirPDF(datos) == .abierto(paginas: 3, fuera: 0))
        let conTexto = modelo.lector.paginas.count { $0.contenido.texto != nil }
        let empieza = Date.now
        await modelo.leer(context: context)
        let tarda = Date.now.timeIntervalSince(empieza)

        var lineas = ["Servidor: \(ProxyConfig.baseURL.host() ?? "?") · páginas con texto digital: \(conTexto) de 3 · \(Int(tarda)) s"]
        var leidos: [VisionTransaction] = []
        for pagina in modelo.lector.paginas {
            lineas.append("Página \(pagina.numero): \(pagina.estado.map { "\($0)" } ?? "sin leer")")
            for t in pagina.respuesta?.transactions ?? [] {
                lineas.append("  \(t.date ?? "?") · \(t.amount ?? 0) \(t.currency ?? "—") · \(t.merchant ?? t.note ?? "?")")
                leidos.append(t)
            }
            for c in pagina.respuesta?.installments ?? [] {
                lineas.append("  cuota \(c.current ?? 0)/\(c.total ?? 0) de \(c.merchant ?? "?") · \(c.originalAmount ?? 0) · "
                              + "capital \(c.principal ?? 0) · interés \(c.interest ?? 0) · mes \(c.monthlyAmount ?? 0)")
            }
        }
        let r = try #require(modelo.resultado)
        lineas += r.coinciden.map { "COINCIDE  \($0.banco.nombre) \($0.banco.monto) = \($0.yala.nombre)\($0.otroNombre ? " (otro nombre)" : "")" }
        lineas += r.montoDistinto.map { "OTRO MONTO  \($0.banco.nombre) \($0.banco.monto) ≠ \($0.yala.nombre) \($0.yala.monto)" }
        lineas += r.posibles.map { "¿EL MISMO?  \($0.banco.nombre) \($0.banco.monto) ~ \($0.yala.nombre) \($0.yala.monto) · \($0.motivo)" }
        lineas += r.faltan.map { "FALTA  \($0.nombre) \($0.monto)" }
        lineas += r.soloEnYala.map { "SOLO EN YALA  \($0.nombre) \($0.monto)" }
        lineas += r.otraMoneda.map { "OTRA MONEDA  \($0.nombre) \($0.monto)" }
        lineas += r.propuestas.values.map { "COMPRA EN CUOTAS  \($0)" }
        let salida = lineas.joined(separator: "\n")
        print(salida)
        if !Self.variable("PDF_SALIDA").isEmpty {
            try salida.write(toFile: Self.variable("PDF_SALIDA"), atomically: true, encoding: .utf8)
        }

        let sinLeer = modelo.lector.paginas.filter { !$0.yaLeida }.count
        #expect(sinLeer == 0)
        #expect(leidos.count == Self.esperados.count)
        let montosLeidos: [Double] = leidos.map { abs($0.amount ?? 0) }.sorted()
        let montosDelPDF: [Double] = Self.esperados.map { abs($0.1) }.sorted()
        #expect(montosLeidos == montosDelPDF)
        let nombres = Set(r.coinciden.map(\.yala.nombre))
        #expect(nombres.isSuperset(of: ["Wong", "Uber", "Almuerzo", "Latam"]))
        #expect(r.montoDistinto.contains { $0.yala.nombre == "Inkafarma" } || r.posibles.contains { $0.yala.nombre == "Inkafarma" })
        for monto in [-44.90, -212.75, -8.50] { #expect(r.faltan.contains { abs($0.monto - monto) < 0.01 }, "\(monto)") }
        #expect(r.soloEnYala.contains { $0.nombre == "Taxi aeropuerto" })
        let cuotas: [VisionInstallment] = modelo.lector.paginas.flatMap { $0.respuesta?.installments ?? [] }
        #expect(cuotas.contains { $0.total == 12 && $0.originalAmount == 2_400 })
    }
}
