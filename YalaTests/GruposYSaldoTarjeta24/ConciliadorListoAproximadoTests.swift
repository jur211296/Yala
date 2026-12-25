//
//  ConciliadorListoAproximadoTests.swift
//  YalaTests / GruposYSaldoTarjeta24
//
//  «Listo» marca con «≈» las mismas cifras que la pantalla anterior: las que salen de un total que Yala calculó en una compra
//  en cuotas (YAL-748). La escena es la de `ConciliacionCuotasModeloTests`. Datos inventados.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Grupos y saldo · «Listo» del conciliador marca lo aproximado", .serialized)
struct ConciliadorListoAproximadoTests {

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

    @Test("Con la compra calculada registrada, el saldo que queda lleva «≈»; la diferencia, no")
    func registrada() async throws {
        try await escena { e in
            let id = try #require(e.gasto("Muebles Nogal")?.banco.id)
            e.modelo.separar(id)
            #expect(e.modelo.propuesta(id)?.montoAproximado == true)
            let r = try #require(e.modelo.resultado)
            #expect(e.modelo.esAproximado(r, delBanco: false) && e.modelo.esAproximado(r, delBanco: true))
            e.modelo.confirmar(.registrar, context: e.context, currencyConverter: CurrencyConverter())
            let resumen = try #require(e.modelo.resumen)
            #expect(resumen.aproximado == .init(final: true, banco: true, diferencia: false))
            #expect(resumen.lineas.map(\.aproximado) == [resumen.aproximado])
        }
    }

    @Test("Sin registrarla, el saldo es exacto y lo que falta con el banco lleva «≈»")
    func sinRegistrar() async throws {
        try await escena { e in
            let id = try #require(e.gasto("Muebles Nogal")?.banco.id)
            e.modelo.separar(id)
            e.modelo.marcadas.remove(id)
            e.modelo.confirmar(.registrar, context: e.context, currencyConverter: CurrencyConverter())
            #expect(e.modelo.resumen?.aproximado == .init(final: false, banco: true, diferencia: true))
        }
    }

    @Test("Con los totales del banco, nada lleva «≈»")
    func exacto() async throws {
        try await escena { e in
            e.modelo.confirmar(.registrar, context: e.context, currencyConverter: CurrencyConverter())
            #expect(e.modelo.resumen?.aproximado == .init())
        }
    }

    /// Todo importe de la pantalla dice si es aproximado.
    @Test func laPantallaLoDice() throws {
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let vista = try String(contentsOf: raiz.appendingPathComponent(
            "Yala/App/Views/Accounts/Conciliador/ConciliadorListoView.swift"), encoding: .utf8)
        #expect(vista.contains("isEstimate: aproximado)"))
        #expect(vista.components(separatedBy: "aproximado.diferencia").count - 1 == 4)
        #expect(vista.components(separatedBy: "aproximado.final").count - 1 == 2)
        #expect(vista.components(separatedBy: "aproximado.banco").count - 1 == 2)
    }
}
