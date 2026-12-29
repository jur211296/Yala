//
//  ImportarSinPisarElSaldoNiLaCategoriaTests.swift
//  YalaTests / LoteHallazgos28Dic
//
//  Card YAL-816: los dos casos que YAL-785 dejó abiertos. Lo que otro dispositivo le cambia al saldo inicial que la
//  importación retrocede de fecha, o a la categoría que estrena subcategoría, se conserva aunque llegue mientras se guarda,
//  y la importación deja lo suyo: la fecha y la subcategoría nuevas.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Importar · el saldo inicial y la categoría conservan el cambio ajeno", .serialized)
struct ImportarSinPisarElSaldoNiLaCategoriaTests {

    /// Cuándo llega el cambio de otro dispositivo.
    enum Momento: CaseIterable {
        /// Antes de la última comprobación.
        case antes
        /// Con la comprobación hecha, mientras se escribe el archivo.
        case durante
    }

    private struct FalloForzado: Error {}

    private static let fechaDelSaldo = Date(timeIntervalSince1970: 1_780_000_000)
    private static let archivoViejo = """
        date,amount,currency,category,subcategory,tags,note
        2025-03-10,-12.50,PEN,Cat 1,Sub 1.0,,Pan
        """

    private static func primeroDeMarzo() throws -> Date {
        try #require(Calendar.current.date(from: DateComponents(year: 2025, month: 3, day: 1)))
    }

    nonisolated private static func saldos(_ context: ModelContext) throws -> [TransactionItem] {
        try context.fetch(FetchDescriptor<TransactionItem>())
            .filter { $0.balanceAdjustmentType == InitialBalanceService.typeInitialBalance }
    }

    private func bancoConSaldo(moneda: String = "PEN") throws -> BancoEnDisco {
        let banco = try BancoEnDisco(moneda: moneda)
        let saldo = TransactionItem(date: Self.fechaDelSaldo, amount: 100, currencyCode: moneda)
        saldo.account = banco.cuenta
        saldo.balanceAdjustmentType = InitialBalanceService.typeInitialBalance
        banco.context.insert(saldo)
        saldo.recalculatePreferredCurrency(context: banco.context)
        try banco.context.save()
        return banco
    }

    private static func seams(_ momento: Momento, _ ajeno: @escaping @Sendable () throws -> Void) -> ImportFueraDelHilo.Seams {
        let veces = UnaVez()
        switch momento {
        case .antes: return .init(beforeSave: { if veces.toca() { try ajeno() } })
        case .durante: return .init(save: { if veces.toca() { try ajeno() }; try $0.save() })
        }
    }

    // MARK: - El saldo inicial

    @Test("El saldo inicial retrocede y conserva el importe y la nota que otro le puso", arguments: Momento.allCases)
    func elSaldoConservaElCambioAjeno(_ momento: Momento) async throws {
        let banco = try bancoConSaldo()
        defer { banco.retirar() }
        let container = banco.container
        let resumen = try await banco.importarComoLaHoja(
            url: banco.escribirCSV(Self.archivoViejo),
            seams: Self.seams(momento) {
                let nube = ModelContext(container)
                let saldo = try #require(try Self.saldos(nube).first)
                saldo.amount = 250
                saldo.amountInPreferredCurrency = 250
                saldo.note = "Corregido en el iPad"
                try nube.save()
            })
        #expect(resumen.createdCount == 1)

        let saldos = try Self.saldos(ModelContext(container))
        let saldo = try #require(saldos.first)
        #expect(saldos.count == 1)
        #expect(saldo.amount == 250)
        #expect(saldo.amountInPreferredCurrency == 250)
        #expect(saldo.note == "Corregido en el iPad")
        #expect(saldo.date == (try Self.primeroDeMarzo()))
        // La pantalla lo ve sin recargar.
        #expect(try Self.saldos(banco.context).first?.amount == 250)

        // Deshacer devuelve la fecha y deja el cambio ajeno.
        try await ImportUndoService.undo(in: banco.context)
        let devuelto = try #require(try Self.saldos(ModelContext(container)).first)
        #expect(devuelto.date == Self.fechaDelSaldo)
        #expect(devuelto.amount == 250)
        #expect(try ModelContext(container).fetchCount(FetchDescriptor<TransactionItem>()) == 1)
    }

    /// La fecha entra en la conversión: con la cuenta en dólares, el saldo se convierte con la tasa de su día nuevo.
    @Test("Al retroceder se reconvierte con la tasa del día nuevo y el importe de otro")
    func seReconvierteConLoUltimo() async throws {
        let banco = try bancoConSaldo(moneda: "USD")
        defer { banco.retirar() }
        let container = banco.container
        _ = try await banco.importarComoLaHoja(
            url: banco.escribirCSV(Self.archivoViejo.replacingOccurrences(of: ",PEN,", with: ",USD,")),
            seams: Self.seams(.antes) {
                let nube = ModelContext(container)
                try #require(try Self.saldos(nube).first).amount = 200
                try nube.save()
            })
        let saldo = try #require(try Self.saldos(ModelContext(container)).first)
        let esperado = CurrencyConverter.shared.convertChecked(
            200, from: "USD", to: "PEN", on: try Self.primeroDeMarzo(), context: banco.context)
        #expect(saldo.amount == 200)
        #expect(abs(saldo.amountInPreferredCurrency - (esperado.amount as NSDecimalNumber).doubleValue) < 0.001)
        #expect(saldo.isExchangeRateProvisional == !esperado.quality.isExact)
    }

    /// Las partes del saldo pasadas a cuotas comparten su fecha (YAL-399).
    @Test("La parte en cuotas retrocede con el saldo")
    func laParteEnCuotasVaConElSaldo() async throws {
        let banco = try bancoConSaldo()
        defer { banco.retirar() }
        let parte = TransactionItem(date: Self.fechaDelSaldo, amount: -40, currencyCode: "PEN")
        parte.account = banco.cuenta
        parte.balanceAdjustmentType = SaldoInicialEnCuotasLogic.tipoParte
        parte.installmentCount = 6
        banco.context.insert(parte)
        try banco.context.save()
        _ = try await banco.importarComoLaHoja(url: banco.escribirCSV(Self.archivoViejo))
        let fechas = try ModelContext(banco.container).fetch(FetchDescriptor<TransactionItem>())
            .filter { $0.balanceAdjustmentType != nil }.map(\.date)
        #expect(fechas == Array(repeating: try Self.primeroDeMarzo(), count: 2))
    }

    /// Todo o nada: la fecha se mueve en un guardado propio, y si el del archivo falla vuelve con su conversión.
    @Test("Si el guardado falla, no entra nada y el saldo queda como estaba", arguments: [false, true])
    func siFallaNoQuedaNada(conCambioAjeno: Bool) async throws {
        let banco = try bancoConSaldo(moneda: "USD")
        defer { banco.retirar() }
        let container = banco.container
        let antes = try #require(try Self.saldos(ModelContext(container)).first)
        let convertido = antes.amountInPreferredCurrency
        let url = try banco.escribirCSV(Self.archivoViejo.replacingOccurrences(of: ",PEN,", with: ",USD,"))
        await #expect(throws: FalloForzado.self) {
            try await banco.importarComoLaHoja(url: url, seams: .init(save: { _ in
                if conCambioAjeno {
                    let nube = ModelContext(container)
                    try #require(try Self.saldos(nube).first).amount = 300
                    try nube.save()
                }
                throw FalloForzado()
            }))
        }
        let fresco = ModelContext(container)
        let saldo = try #require(try Self.saldos(fresco).first)
        #expect(try fresco.fetchCount(FetchDescriptor<TransactionItem>()) == 1)
        #expect(saldo.date == Self.fechaDelSaldo)
        #expect(saldo.amount == (conCambioAjeno ? 300 : 100))
        if conCambioAjeno {
            #expect(saldo.isExchangeRateProvisional, "su conversión se hizo con otra fecha: la repasa el reparador")
        } else {
            #expect(saldo.amountInPreferredCurrency == convertido)
        }
        #expect(ImportUndoService.current() == nil)
    }

    // MARK: - La categoría que estrena subcategoría

    private static let archivoConSubcategoria = """
        date,amount,currency,category,subcategory,tags,note
        2025-03-10,-12.50,PEN,Cat 1,Nueva,,Pan
        2025-03-11,-3,PEN,Cat 1,Nueva,,Café
        """

    @Test("La categoría conserva el nombre y el color de otro, y estrena su subcategoría", arguments: Momento.allCases)
    func laCategoriaConservaElCambioAjeno(_ momento: Momento) async throws {
        let banco = try BancoEnDisco()
        defer { banco.retirar() }
        let container = banco.container
        let resumen = try await banco.importarComoLaHoja(
            url: banco.escribirCSV(Self.archivoConSubcategoria),
            seams: Self.seams(momento) {
                let nube = ModelContext(container)
                let categoria = try #require(try nube.fetch(FetchDescriptor<Yala.Category>()).first { $0.name == "Cat 1" })
                categoria.colorHex = "#123456"
                categoria.sortOrder = 77
                try nube.save()
            })
        #expect(resumen.createdCount == 2)

        let categorias = try ModelContext(container).fetch(FetchDescriptor<Yala.Category>())
        let categoria = try #require(categorias.first { $0.name == "Cat 1" })
        #expect(categorias.count == 10)
        #expect(categoria.colorHex == "#123456")
        #expect(categoria.sortOrder == 77)
        let nuevas = (categoria.subcategories ?? []).filter { $0.name == "Nueva" }
        #expect(nuevas.count == 1)
        #expect(nuevas.first?.transactions?.count == 2)
        // La pantalla ve la subcategoría en su categoría.
        let enPantalla = try #require(try banco.context.fetch(FetchDescriptor<Yala.Category>()).first { $0.name == "Cat 1" })
        #expect(enPantalla.subcategories?.contains { $0.name == "Nueva" } == true)

        // Deshacer quita la subcategoría y deja la categoría, con lo de otro.
        try await ImportUndoService.undo(in: banco.context)
        let despues = try #require(
            try ModelContext(container).fetch(FetchDescriptor<Yala.Category>()).first { $0.name == "Cat 1" })
        #expect(despues.subcategories?.count == 3)
        #expect(despues.colorHex == "#123456")
    }

    @Test("Con la categoría también nueva, la subcategoría cuelga de ella")
    func categoriaYSubcategoriaNuevas() async throws {
        let banco = try BancoEnDisco()
        defer { banco.retirar() }
        _ = try await banco.importarComoLaHoja(
            url: banco.escribirCSV(Self.archivoConSubcategoria.replacingOccurrences(of: "Cat 1", with: "Mascotas")))
        let categoria = try #require(
            try ModelContext(banco.container).fetch(FetchDescriptor<Yala.Category>()).first { $0.name == "Mascotas" })
        #expect(categoria.subcategories?.map(\.name) == ["Nueva"])
    }
}

/// `true` solo la primera vez, desde cualquier hilo.
nonisolated private final class UnaVez: @unchecked Sendable {
    private let lock = NSLock()
    private var hecho = false
    func toca() -> Bool { lock.withLock { defer { hecho = true }; return !hecho } }
}
