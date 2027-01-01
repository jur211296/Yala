//
//  ElegirGastoTests.swift
//  YalaTests
//
//  El buscador «Elige el gasto» (devoluciones, propuesta E, pieza 4; YAL-923): encuentra un gasto de hoy o de hace meses
//  por nombre, nota y monto, no ofrece lo que no puede recibir una devolución, sugiere sin elegir y no guarda nada.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Devoluciones · elegir el gasto", .serialized)
struct ElegirGastoTests {

    private static let calendario: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Lima")!
        return c
    }()
    fileprivate static let ahora = calendario.date(from: DateComponents(year: 2026, month: 12, day: 30, hour: 18))!

    private static func dia(_ mes: Int, _ dia: Int, hora: Int = 12, anio: Int = 2026) -> Date {
        calendario.date(from: DateComponents(year: anio, month: mes, day: dia, hour: hora))!
    }

    @MainActor
    private final class Escenario {
        let context: ModelContext
        let visa = Account(name: "Visa", currencyCode: "PEN", colorHex: "#3D36B3", iconName: "creditcard", type: "credit")
        let comida = Yala.Category(name: "Alimentación", colorHex: "#22C55E", isIncome: false)
        let ingresos = Yala.Category(name: "Ingresos", colorHex: "#00AA88", isIncome: true)
        let delivery: Subcategory

        init() throws {
            context = try makeTestContext()
            context.insert(visa)
            context.insert(comida)
            context.insert(ingresos)
            delivery = Subcategory(name: "Delivery", category: comida)
            context.insert(delivery)
        }

        @discardableResult
        func gasto(_ nota: String?, _ importe: Double, _ fecha: Date, divisa: String = "PEN",
                   enPreferida: Double? = nil, cambios: (TransactionItem) -> Void = { _ in }) -> TransactionItem {
            let tx = TransactionItem(
                date: fecha, amount: importe, currencyCode: divisa, note: nota, category: comida, subcategory: delivery,
                account: visa, amountInPreferredCurrency: enPreferida ?? importe, preferredCurrencyCode: "PEN")
            cambios(tx)
            context.insert(tx)
            return tx
        }

        func candidatos() throws -> [ElegirGastoLogic.Candidato] {
            try ElegirGastoLogic.leer(context).map {
                ElegirGastoLogic.candidato(
                    $0, preferida: "PEN", etiquetas: [], converter: MockCurrencyConverter(fixedRate: 4),
                    ahora: ElegirGastoTests.ahora)
            }
        }

        func notas(_ texto: String) throws -> [String] {
            ElegirGastoLogic.buscar(try candidatos(), .init(texto: texto)).map { $0.nota ?? "—" }
        }
    }

    private func conHistorial() throws -> Escenario {
        let e = try Escenario()
        e.gasto("Delivery en casa", -100, Self.dia(12, 30))
        e.gasto("Sushi con Ana", -98.5, Self.dia(10, 17))
        e.gasto("Cumpleaños de José", -1234.5, Self.dia(3, 2, anio: 2025))
        e.gasto(nil, -12, Self.dia(11, 5))
        try e.context.save()
        return e
    }

    // MARK: - Encontrar

    @Test func encuentraDeHoyYDeHaceMeses_porNombreNotaYMonto() throws {
        let e = try conHistorial()
        #expect(try e.notas("en casa") == ["Delivery en casa"])
        #expect(try e.notas("sushi") == ["Sushi con Ana"])
        #expect(try e.notas("cumpleanos jose") == ["Cumpleaños de José"])
        #expect(try e.notas("100") == ["Delivery en casa"])
        #expect(try e.notas("S/ 98,50") == ["Sushi con Ana"])
        #expect(try e.notas("1,234.50") == ["Cumpleaños de José"])
        #expect(try e.notas("hotel").isEmpty)
    }

    @Test func variasPalabras_seExigenTodas_enCualquierCampo() throws {
        let e = try conHistorial()
        #expect(try e.notas("ana visa") == ["Sushi con Ana"])
        #expect(try e.notas("ana S/ 98.50") == ["Sushi con Ana"])
        #expect(try e.notas("ana 100").isEmpty)
        #expect(try e.notas("visa delivery").count == 4)
    }

    @Test func sinTexto_saleTodoElHistorial_delMasRecienteAlMasAntiguo() throws {
        let e = try conHistorial()
        #expect(try e.notas("  ") == ["Delivery en casa", "—", "Sushi con Ana", "Cumpleaños de José"])
    }

    // MARK: - Lo que no se ofrece

    @Test func noOfreceLoQueNoPuedeRecibirUnaDevolucion() throws {
        let e = try Escenario()
        let hoy = Self.dia(12, 30)
        let grupos = Account(name: "Grupos PEN", currencyCode: "PEN", colorHex: "#111111", iconName: "person.2", type: "checking")
        grupos.isSystemAccount = true
        e.context.insert(grupos)
        e.gasto("bueno", -50, hoy)
        e.gasto("bueno de una meta", -50, hoy) { $0.metaRef = "uso:1" }
        e.gasto("devolución", 50, hoy)
        e.gasto("ingreso", 50, hoy) { $0.category = e.ingresos; $0.subcategory = nil }
        e.gasto("ingreso corregido", -50, hoy) { $0.category = e.ingresos; $0.subcategory = nil }
        e.gasto("transferencia", -50, hoy) { $0.balanceAdjustmentType = TransactionItem.adjustmentTypeTransfer }
        e.gasto("transferencia vieja", -50, hoy) { $0.transferPairID = "par" }
        e.gasto("ajuste", -50, hoy) { $0.balanceAdjustmentType = "adjustment" }
        e.gasto("saldo inicial", -50, hoy) { $0.balanceAdjustmentType = "initial_balance" }
        e.gasto("gasto de grupo", -50, hoy) { $0.splitExpenseID = "g"; $0.splitGroupZoneID = "z" }
        e.gasto("préstamo", -50, hoy) { $0.splitSettlementID = "p"; $0.splitGroupZoneID = "z" }
        e.gasto("cuenta de grupos", -50, hoy) { $0.account = grupos }
        try e.context.save()
        #expect(Set(try e.notas("")) == ["bueno", "bueno de una meta"])
    }

    /// Todo lo que se ofrece lo acepta `DevolucionesService`; el préstamo aprobado en la Bandeja, que no lleva marca, no.
    @Test func noOfreceUnPrestamoAprobadoEnLaBandeja() throws {
        let e = try Escenario()
        let hoy = Self.dia(12, 30)
        e.gasto("bueno", -50, hoy)
        let salida = e.gasto("préstamo a Diego", -500, hoy)
        let pago = SplitSettlement(
            groupZoneID: "zona-1", fromMemberID: "yo", toMemberID: "diego", amount: 500, currencyCode: "PEN", date: hoy)
        pago.isLoan = true
        pago.isConfirmed = true
        e.context.insert(pago)
        let marca = InboxDraft(
            note: "Préstamo", sourceType: .groupSettlement, status: .approved, splitGroupZoneID: "zona-1",
            splitSettlementID: pago.id.uuidString)
        e.context.insert(marca)
        marca.approvedTransaction = salida
        try e.context.save()
        #expect(try e.notas("") == ["bueno"])
        #expect(!DevolucionesService.puedeRecibirDevoluciones(salida, context: e.context))
        for gasto in try ElegirGastoLogic.leer(e.context) {
            #expect(DevolucionesService.puedeRecibirDevoluciones(gasto, context: e.context))
        }
    }

    @Test func leerYBuscar_noCambiaNada() throws {
        let e = try conHistorial()
        let antes = try e.context.fetchCount(FetchDescriptor<TransactionItem>())
        _ = ElegirGastoLogic.resultado(
            try e.candidatos(), criterio: .init(), referencia: .init(importe: 30, divisa: "PEN"),
            ahora: Self.ahora, calendar: Self.calendario)
        #expect(!e.context.hasChanges)
        #expect(try e.context.fetchCount(FetchDescriptor<TransactionItem>()) == antes)
    }

    // MARK: - Sugerencias

    private func sugeridas(_ e: Escenario, _ referencia: ElegirGastoLogic.Referencia?, texto: String = "") throws -> [String] {
        ElegirGastoLogic.resultado(
            try e.candidatos(), criterio: .init(texto: texto), referencia: referencia, ahora: Self.ahora,
            calendar: Self.calendario).sugerencias.map { $0.nota ?? "—" }
    }

    @Test func sugiereHastaTresRecientes_deEseMontoOMas() throws {
        let e = try Escenario()
        e.gasto("justo", -30, Self.dia(12, 30))
        e.gasto("menor", -29.99, Self.dia(12, 29))
        e.gasto("segundo", -80, Self.dia(12, 28))
        e.gasto("primer día que cuenta", -45, Self.dia(12, 1, hora: 0))
        e.gasto("demasiado viejo", -45, Self.dia(11, 30, hora: 23))
        e.gasto("con fecha futura", -45, Self.dia(12, 31, hora: 0))
        try e.context.save()
        let treinta = ElegirGastoLogic.Referencia(importe: 30, divisa: "PEN")
        #expect(try sugeridas(e, treinta) == ["justo", "segundo", "primer día que cuenta"])
        #expect(try sugeridas(e, treinta, texto: "justo").isEmpty)
        #expect(try sugeridas(e, nil).isEmpty)
        #expect(try sugeridas(e, .init(importe: 0, divisa: "PEN")).isEmpty)
        e.gasto("cuarto", -90, Self.dia(12, 30, hora: 15))
        #expect(try sugeridas(e, treinta) == ["cuarto", "justo", "segundo"])
    }

    @Test func otraMoneda_seComparaEnLaPrincipal() throws {
        let e = try Escenario()
        e.gasto("diez dólares", -10, Self.dia(12, 30), divisa: "USD", enPreferida: -35)
        try e.context.save()
        #expect(try sugeridas(e, .init(importe: 30, divisa: "PEN", importeEnPreferida: 30)) == ["diez dólares"])
        #expect(try sugeridas(e, .init(importe: 40, divisa: "PEN", importeEnPreferida: 40)).isEmpty)
    }

    /// Un convertido que no se escribió (0) o que es de otra moneda principal se reconvierte: a 4 por euro, 10 son 40.
    @Test func otraMoneda_sinConvertidoGuardado_seReconvierteSoloEnLoReciente() throws {
        let e = try Escenario()
        e.gasto("sin escribir", -10, Self.dia(12, 30), divisa: "EUR", enPreferida: 0)
        e.gasto("de otra principal", -10, Self.dia(12, 29), divisa: "EUR", enPreferida: -11) {
            $0.preferredCurrencyCode = "USD"
        }
        e.gasto("viejo", -10, Self.dia(6, 1), divisa: "EUR", enPreferida: 0)
        try e.context.save()
        #expect(try sugeridas(e, .init(importe: 39, divisa: "PEN", importeEnPreferida: 39))
            == ["sin escribir", "de otra principal"])
        #expect(try sugeridas(e, .init(importe: 41, divisa: "PEN", importeEnPreferida: 41)).isEmpty)
        #expect(try e.candidatos().last?.importeEnPreferida == nil)
    }

    // MARK: - Por mes y día

    @Test func agrupaPorMesYDia_yElTramoNoCambiaElTotalDelMes() throws {
        let e = try conHistorial()
        e.gasto("otro de hoy", -5, Self.dia(12, 30, hora: 9))
        e.gasto("otro de diciembre", -5, Self.dia(12, 2))
        try e.context.save()
        let gastos = ElegirGastoLogic.buscar(try e.candidatos(), .init())
        let todos = ElegirGastoLogic.meses(gastos, limite: 100, calendar: Self.calendario)
        #expect(todos.map(\.total) == [3, 1, 1, 1])
        #expect(todos[0].dias.map { $0.gastos.count } == [2, 1])
        #expect(todos[0].dias[0].gastos.map(\.nota) == ["Delivery en casa", "otro de hoy"])
        let tramo = ElegirGastoLogic.meses(gastos, limite: 2, calendar: Self.calendario)
        #expect(tramo.map(\.total) == [3])
        #expect(tramo.flatMap(\.dias).flatMap(\.gastos).count == 2)
    }

    // MARK: - Textos

    @Test func textos_enLosDieciseisIdiomas() throws {
        let recursos = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("Yala/Resources")
        func tabla(_ idioma: String) throws -> [String: String] {
            let url = recursos.appendingPathComponent("\(idioma).lproj/DevolucionesEBuscadorIphone.strings")
            return try #require(NSDictionary(contentsOf: url) as? [String: String], "No se lee \(idioma)")
        }
        func huecos(_ texto: String) -> [String] {
            texto.matches(of: /%(\d\$)?[@d]/).map { String($0.output.0) }.sorted()
        }
        let base = try tabla("es-419")
        #expect(base.count == 13)
        for idioma in ["de", "en-GB", "en", "es-419", "es-AR", "es-ES", "es", "fr", "it", "ja", "nl", "pl", "pt-BR",
                       "pt-PT", "pt", "zh-Hans"] {
            let textos = try tabla(idioma)
            #expect(Set(textos.keys) == Set(base.keys), "\(idioma)")
            for (clave, valor) in textos {
                #expect(!valor.isEmpty && huecos(valor) == huecos(base[clave] ?? ""), "\(idioma) · \(clave)")
            }
        }
    }
}
