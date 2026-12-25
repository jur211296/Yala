//
//  VentasSinLeerTests.swift
//  YalaTests / GruposYSaldoTarjeta24
//
//  Si falla la primera lectura de las ventas, todo cobro con pago enlazado se aparta de los ingresos, pero el Flujo de caja no
//  dice que sea de una venta (YAL-748).
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Grupos y saldo · las ventas que no se dejan leer", .serialized)
@MainActor
struct VentasSinLeerTests {

    @Test("Sin ninguna lectura buena: fuera de ingresos y sin llamarlo venta; con una, la venta sí")
    func respaldo() throws {
        let context = try makeTestContext()
        PrestamosEnEstadisticas._testReset()
        defer { PrestamosEnEstadisticas._testReset() }
        let ahora = Date(timeIntervalSince1970: 1_792_000_000)
        let venta = ScheduledPayment(name: "iPhone 13", amount: 300, currencyCode: "PEN", transactionType: "income",
                                     nextDueDate: ahora)
        venta.saleTotal = 1_800
        venta.saleCountsAs = VentaCuotasLogic.Modo.devolucion.rawValue
        context.insert(venta)
        let cobro = TransactionItem(date: ahora, amount: 300, currencyCode: "PEN")
        cobro.scheduledPaymentID = venta.id.uuidString
        let sueldo = TransactionItem(date: ahora, amount: 2_000, currencyCode: "PEN")
        sueldo.scheduledPaymentID = UUID().uuidString
        context.insert(cobro)
        context.insert(sueldo)
        try context.save()

        PrestamosEnEstadisticas._testFallaAlLeer = [.ventas]
        var ajuste = GroupBridgeStatsAdjustment.build(from: [cobro, sueldo], context: context)
        #expect(!ajuste.isSaleRepayment(cobro) && !ajuste.isSaleRepayment(sueldo))
        #expect(ajuste.incomeAwareNative(sueldo) ?? 0 == 0, "sigue apartado de los ingresos")

        PrestamosEnEstadisticas._testFallaAlLeer = []
        ajuste = GroupBridgeStatsAdjustment.build(from: [cobro, sueldo], context: context)
        #expect(ajuste.isSaleRepayment(cobro) && !ajuste.isSaleRepayment(sueldo))
        #expect(ajuste.incomeAwareNative(sueldo) == 2_000)

        // Con esa lectura guardada, otro fallo sigue sabiendo cuál es la venta.
        PrestamosEnEstadisticas._testFallaAlLeer = [.ventas]
        ajuste = GroupBridgeStatsAdjustment.build(from: [cobro, sueldo], context: context)
        #expect(ajuste.isSaleRepayment(cobro) && !ajuste.isSaleRepayment(sueldo))
    }
}
