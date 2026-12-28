//
//  CambioAjenoDuranteElGuardadoTests.swift
//  YalaTests / LoteGuardadoYTipoDeCambio
//
//  Card YAL-785: lo que otro dispositivo le cambia a la cuenta mientras la importación guarda no se pierde. `beforeSave`
//  cubre lo que llega antes de la última comprobación (se repite la pasada); el gancho `save`, lo que llega después, que
//  hasta el 27-dic-2026 volvía a su valor viejo.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Importar · el cambio ajeno durante el guardado se conserva", .serialized)
struct CambioAjenoDuranteElGuardadoTests {

    private static let archivo = """
    date,amount,currency,category,subcategory,tags,note
    2025-03-01,-12.50,PEN,Cat 1,Sub 1.0,viaje,Pan
    2025-02-28,-8,PEN,Cat 2,Sub 2.1,viaje,Café
    2025-03-02,2500,PEN,Cat 0,Sub 0.1,,Sueldo
    """

    /// Lo que baja de la nube en otro contexto: la cuenta, una categoría, una subcategoría y una etiqueta con otro color.
    nonisolated private static func cambiaDesdeOtroDispositivo(_ container: ModelContainer, conEtiqueta: Bool = true) throws {
        let nube = ModelContext(container)
        nube.autosaveEnabled = false
        let cuenta = try #require(try nube.fetch(FetchDescriptor<Account>()).first)
        cuenta.name = "Renombrada"
        cuenta.colorHex = "#ABCDEF"
        let categoria = try #require(try nube.fetch(FetchDescriptor<Yala.Category>()).first { $0.name == "Cat 1" })
        categoria.colorHex = "#123456"
        let subcategoria = try #require(try nube.fetch(FetchDescriptor<Subcategory>()).first { $0.name == "Sub 1.0" })
        subcategoria.colorHex = "#0F0F0F"
        if conEtiqueta {
            let etiqueta = try #require(try nube.fetch(FetchDescriptor<Yala.Tag>()).first { $0.name == "viaje" })
            etiqueta.colorHex = "#654321"
        }
        nube.insert(TransactionItem(date: .distantPast, amount: -7, currencyCode: "PEN", account: cuenta))
        try nube.save()
    }

    private func comprueba(_ container: ModelContainer, importados: Int, conEtiqueta: Bool = true) throws {
        let fresco = ModelContext(container)
        let cuenta = try #require(try fresco.fetch(FetchDescriptor<Account>()).first)
        #expect(cuenta.name == "Renombrada")
        #expect(cuenta.colorHex == "#ABCDEF")
        #expect(cuenta.transactions?.count == importados + 1)
        let categorias = try fresco.fetch(FetchDescriptor<Yala.Category>())
        #expect(categorias.first { $0.name == "Cat 1" }?.colorHex == "#123456")
        #expect(categorias.first { $0.name == "Cat 1" }?.transactions?.count == 1)
        let subcategorias = try fresco.fetch(FetchDescriptor<Subcategory>())
        #expect(subcategorias.first { $0.name == "Sub 1.0" }?.colorHex == "#0F0F0F")
        #expect(subcategorias.first { $0.name == "Sub 1.0" }?.transactions?.count == 1)
        if conEtiqueta {
            let etiqueta = try #require(try fresco.fetch(FetchDescriptor<Yala.Tag>()).first { $0.name == "viaje" })
            #expect(etiqueta.colorHex == "#654321")
            #expect(etiqueta.transactions?.count == 2)
        }
        #expect(try fresco.fetch(FetchDescriptor<TransactionItem>()).allSatisfy { $0.account != nil })
    }

    private func banco() throws -> BancoEnDisco {
        let banco = try BancoEnDisco()
        banco.context.insert(Yala.Tag(name: "viaje"))
        try banco.context.save()
        return banco
    }

    /// `true`: el cambio llega con la comprobación ya hecha, mientras se escribe. `false`: justo antes, con `beforeSave`.
    @Test("El cambio ajeno a la cuenta, la categoría y la etiqueta queda, y lo importado también", arguments: [true, false])
    func elCambioAjenoSeConserva(durante: Bool) async throws {
        let banco = try banco()
        defer { banco.retirar() }
        let container = banco.container
        let veces = Veces()
        let ajeno: @Sendable () throws -> Void = {
            guard veces.suma() == 1 else { return }
            try Self.cambiaDesdeOtroDispositivo(container)
        }
        let resumen = try await banco.importarComoLaHoja(
            url: banco.escribirCSV(Self.archivo),
            seams: durante
                ? .init(save: { try ajeno(); try $0.save() })
                : .init(beforeSave: { try ajeno() }))
        #expect(resumen.createdCount == 3)
        #expect(veces.valor == (durante ? 1 : 2), "lo que llega antes repite la pasada; lo que llega durante, no")
        try comprueba(container, importados: 3)
        // La pantalla ve las dos cosas.
        #expect(banco.cuenta.name == "Renombrada")
        #expect(banco.cuenta.transactions?.count == 4)
    }

    /// Un archivo con saldo inicial también enlaza ese movimiento a la cuenta.
    @Test("Con un saldo inicial en el archivo, tampoco se pisa la cuenta")
    func conSaldoInicial_tampocoSePisa() async throws {
        let banco = try banco()
        defer { banco.retirar() }
        _ = InitialBalanceService.ensureBalanceAdjustmentSubcategoryExists(context: banco.context)
        try banco.context.save()
        let container = banco.container
        let url = try banco.escribirCSV("""
            date,amount,currency,account,category,subcategory,kind
            2025-01-01,500,PEN,Banco,,,initial_balance
            2025-03-01,-10,PEN,Banco,Cat 1,Sub 1.0,expense
            """)
        let resumen = try await ImportFueraDelHilo.importAndSave(
            from: url, destination: .accountColumn(allowedNewAccountKeys: nil), in: banco.context,
            skippingDuplicates: true, remembersForUndo: true, seams: .init(save: {
                try Self.cambiaDesdeOtroDispositivo(container, conEtiqueta: false)
                try $0.save()
            }))
        #expect(resumen.initialBalanceCount == 1)
        try comprueba(container, importados: 2, conEtiqueta: false)
        let saldo = try ModelContext(container).fetch(FetchDescriptor<TransactionItem>())
            .filter { $0.balanceAdjustmentType == InitialBalanceService.typeInitialBalance }
        #expect(saldo.map(\.amount) == [500])
        #expect(saldo.first?.subcategory != nil)
    }
}

/// Cuántas veces pasó algo, desde cualquier hilo.
nonisolated private final class Veces: @unchecked Sendable {
    private let lock = NSLock()
    private var cuenta = 0
    var valor: Int { lock.withLock { cuenta } }
    func suma() -> Int { lock.withLock { cuenta += 1; return cuenta } }
}
