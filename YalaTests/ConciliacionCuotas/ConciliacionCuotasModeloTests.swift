//
//  ConciliacionCuotasModeloTests.swift
//  YalaTests
//
//  Las compras en cuotas de punta a punta en el conciliador (YAL-715): leer la tabla, elegir y guardar en SwiftData, con la
//  lectura de mentira. Datos inventados.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite(.serialized)
struct ConciliacionCuotasModeloTests {

    private static let calendario = Calendar.current

    private static func dia(_ m: Int, _ d: Int) -> Date {
        calendario.date(from: DateComponents(year: 2026, month: m, day: d, hour: 12)) ?? .distantPast
    }

    @MainActor private struct Escena {
        let modelo: ConciliadorModelo
        let muebles: TransactionItem
        let zapatos: TransactionItem
        let sub: Subcategory
        let context: ModelContext

        func fila(_ nombre: String) -> Int { modelo.resultado?.faltan.first { $0.nombre == nombre }?.id ?? -1 }
        func gasto(_ nombre: String) -> ConciliadorMotor.Convertible? {
            modelo.resultado?.convertibles.first { $0.yala.nombre == nombre }
        }
        func registros() throws -> [TransactionItem] { try context.fetch(FetchDescriptor<TransactionItem>()) }
    }

    /// La tarjeta con corte el 20: faltan una laptop en 12 cuotas y un kiosko; unos muebles y unos zapatos ya están como gasto.
    private func escena(_ cuerpo: (Escena) async throws -> Void) async throws {
        let antes = ConciliadorIAServicio.permisoActual
        ConciliadorIAServicio.permisoActual = { .no }
        defer {
            ConciliadorIAServicio.permisoActual = antes
            DraftService.shared.setContext(nil)
        }
        let context = try makeTestContext()
        let visa = Account(name: "PRUEBA Visa", currencyCode: "PEN", colorHex: "#1A1F71", iconName: "creditcard",
                           type: AccountType.creditCard.rawValue)
        visa.creditCardStatementDay = 20
        visa.creditCardPaymentDay = 10
        context.insert(visa)
        let categoria = Category(name: "Hogar", colorHex: "#5457E8", isIncome: false)
        context.insert(categoria)
        let sub = Subcategory(name: "Tecnología", category: categoria)
        context.insert(sub)
        func registro(_ nota: String, _ monto: Double, _ fecha: Date) -> TransactionItem {
            let tx = TransactionItem(date: fecha, amount: monto, currencyCode: "PEN", note: nota, account: visa,
                                     amountInPreferredCurrency: monto)
            context.insert(tx)
            tx.subcategory = sub
            return tx
        }
        _ = registro("Deuda", -300, Self.dia(6, 1))
        let muebles = registro("Muebles Nogal", -900, Self.dia(10, 3))
        let zapatos = registro("Zapatería Andariega", -480, Self.dia(10, 9))
        try context.save()

        let laptop = CuotasCalculo.plan(monto: 2_400, tea: 0.349, cuotas: 12)?.filas[2]
        let modelo = ConciliadorModelo(
            cuenta: visa, mes: ConciliadorTarjeta.periodo(que: Self.dia(11, 1), statementDay: 20, paymentDay: 10), acceso: .libre,
            lectura: { _, numero in
                guard numero == 1 else {
                    return VisionResponse(imageType: "unknown", transactions: [], confidence: .init(overall: 1, imageType: 1))
                }
                return VisionResponse(
                    imageType: "list",
                    transactions: [
                        VisionTransaction(amount: -7, date: "2026-11-02", merchant: "Kiosko Sol", note: nil, currency: "PEN"),
                        VisionTransaction(amount: -150, date: "2026-11-18", merchant: "Muebles Nogal",
                                          note: "MUEBLES NOGAL CUOTA 02/06", currency: "PEN"),
                    ],
                    confidence: .init(overall: 1, imageType: 1),
                    installments: [
                        VisionInstallment(purchaseDate: "2026-09-14", merchant: "Electro Andina", originalAmount: 2_400, current: 3,
                                          total: 12, principal: laptop?.capital, interest: laptop?.interes,
                                          monthlyAmount: laptop?.cuota),
                        VisionInstallment(purchaseDate: "2026-10-09", merchant: "Zapatería Andariega", originalAmount: 480,
                                          current: 2, total: 3, monthlyAmount: 160),
                    ])
            })
        _ = modelo.abrirImagenes(ConciliadorSemillaUITest.fotos())
        await modelo.leer(context: context)
        for fila in modelo.resultado?.faltan ?? [] { modelo.borrador(fila)?.subcategory = sub }
        try await cuerpo(Escena(modelo: modelo, muebles: muebles, zapatos: zapatos, sub: sub, context: context))
    }

    @Test("Lo que viene elegido: la compra completa, el gasto con total del banco a cuotas, y la dudosa sin elegir")
    func porDefecto() async throws {
        try await escena { e in
            #expect(Set(e.modelo.resultado?.faltan.map(\.nombre) ?? []) == ["Kiosko Sol", "Electro Andina"])
            #expect(e.modelo.marcadas.count == 2)
            #expect(e.modelo.comprasCompletas == [e.fila("Electro Andina")])
            #expect(e.gasto("Zapatería Andariega")?.segura == true && e.gasto("Muebles Nogal")?.segura == false)
            #expect(e.modelo.convertidos == [e.gasto("Zapatería Andariega")?.banco.id ?? -1])
            #expect(e.modelo.cuadraAhora)
        }
    }

    // Mutantes: no llamar a `aplicar` tras aprobar (queda un gasto sin cuotas), o crear otro gasto al convertir.
    @Test("Registrar: la compra entera en su fecha con sus cuotas y su interés; los zapatos, el mismo registro en cuotas")
    func registrar() async throws {
        try await escena { e in
            e.modelo.confirmar(.registrar, context: e.context, currencyConverter: CurrencyConverter())
            let todos = try e.registros()
            let laptop = try #require(todos.first { $0.note == "Electro Andina" })
            #expect(laptop.amount == -2_400)
            #expect(Self.calendario.isDate(laptop.date, inSameDayAs: Self.dia(9, 14)))
            #expect(laptop.installmentCount == 12)
            #expect(abs((laptop.installmentAnnualRate ?? 0) - 0.349) < 0.002)
            #expect(laptop.installmentFirstDueDate.map { Self.calendario.isDate($0, inSameDayAs: Self.dia(10, 10)) } == true)
            #expect(todos.contains { InteresCuotasLogic.leer($0.metaRef)?.cuota == 3 })

            #expect(todos.filter { $0.note == "Zapatería Andariega" }.count == 1)
            #expect(e.zapatos.amount == -480 && e.zapatos.installmentCount == 3 && e.zapatos.installmentAnnualRate == nil)
            #expect(e.zapatos.subcategory?.name == "Tecnología")
            // La dudosa, sin contestar, no se toca.
            #expect(e.muebles.installmentCount == nil && e.muebles.amount == -900)
            #expect(e.modelo.resumen?.registrados == 2)
            #expect(e.modelo.resumen?.pasadosACuotas == 1)
            #expect(e.modelo.resumen?.cuadra == true)
        }
    }

    @Test("Al volver a conciliar, las dos salen como cuotas ya registradas y no se propone nada")
    func otraVez() async throws {
        try await escena { e in
            e.modelo.convertir(e.gasto("Muebles Nogal")?.banco.id ?? -1, true)
            e.modelo.confirmar(.registrar, context: e.context, currencyConverter: CurrencyConverter())
            #expect(e.muebles.installmentCount == 6)
            e.modelo.volverAEmpezar()
            _ = e.modelo.abrirImagenes(ConciliadorSemillaUITest.fotos())
            await e.modelo.leer(context: e.context)
            #expect(Set(e.modelo.resultado?.cuotasRegistradas.map(\.compra.nombre) ?? [])
                    == ["Electro Andina", "Zapatería Andariega", "Muebles Nogal"])
            #expect(e.modelo.resultado?.faltan.isEmpty == true && e.modelo.resultado?.soloEnYala.isEmpty == true)
            #expect(e.modelo.resultado?.cuadraSinCambios == true)
        }
    }

    @Test("«Solo esta cuota» registra un gasto común por la cuota del mes")
    func soloLaCuota() async throws {
        try await escena { e in
            let id = e.fila("Electro Andina")
            let cuota = e.modelo.propuesta(id)?.cuotaDelMes ?? 0
            e.modelo.elegirCompra(id, completa: false)
            #expect(e.modelo.cuadraAhora)
            e.modelo.confirmar(.registrar, context: e.context, currencyConverter: CurrencyConverter())
            let tx = try #require(try e.registros().first { $0.note == "Electro Andina" })
            #expect(tx.amount == -cuota && tx.installmentCount == nil)
            #expect(Self.calendario.isDate(tx.date, inSameDayAs: Self.dia(11, 20)))
        }
    }

    @Test("«No es esta» la propone aparte, marcada, y «Deshacer» vuelve a preguntar")
    func noEsEsta() async throws {
        try await escena { e in
            let id = try #require(e.gasto("Muebles Nogal")?.banco.id)
            let antes = e.modelo.resultados
            e.modelo.separar(id)
            #expect(e.modelo.marcadas.contains(id) && e.modelo.comprasCompletas.contains(id))
            #expect(e.modelo.propuesta(id)?.monto == 900 && e.modelo.propuesta(id)?.montoAproximado == true)
            #expect(e.modelo.separadas(en: e.modelo.resultados.first?.linea.id).map(\.banco.id) == [id])
            #expect(e.modelo.cuadraAhora)
            // El «≈» es de lo que se enseña: sin marcar, el saldo de Yala vuelve a ser exacto.
            let linea = try #require(e.modelo.resultado)
            #expect(e.modelo.esAproximado(linea, delBanco: false) && e.modelo.esAproximado(linea, delBanco: true))
            e.modelo.marcadas.remove(id)
            #expect(!e.modelo.esAproximado(linea, delBanco: false) && e.modelo.esAproximado(linea, delBanco: true))
            e.modelo.deshacerSeparar(id)
            #expect(e.modelo.resultados == antes)
            #expect(!e.modelo.marcadas.contains(id) && !e.modelo.comprasCompletas.contains(id))
        }
    }

    @Test("Corregir el total recalcula la tasa con la cuota del banco y sobrevive a otra respuesta")
    func corregir() async throws {
        try await escena { e in
            let id = e.fila("Electro Andina")
            e.modelo.corregirCompra(id, monto: 2_600, fecha: Self.dia(9, 10))
            e.modelo.separar(e.gasto("Muebles Nogal")?.banco.id ?? -1)
            let compra = try #require(e.modelo.resultado?.propuestas[id])
            #expect(compra.monto == 2_600 && compra.fecha == Self.dia(9, 10))
            #expect(compra.tea > 0 && compra.tea < 0.349)
            #expect(e.modelo.cuadraAhora)
        }
    }

    @Test("A la Bandeja va el total con la fecha de la compra, y los zapatos pasan a cuotas igual")
    func aLaBandeja() async throws {
        try await escena { e in
            e.modelo.confirmar(.bandeja, context: e.context, currencyConverter: CurrencyConverter())
            let borradores = try e.context.fetch(FetchDescriptor<InboxDraft>())
            #expect(borradores.compactMap(\.amount).sorted() == [-2_400, -7])
            #expect(e.zapatos.installmentCount == 3)
        }
    }
}
