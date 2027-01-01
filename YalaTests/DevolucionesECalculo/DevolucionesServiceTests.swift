//
//  DevolucionesServiceTests.swift
//  YalaTests / DevolucionesECalculo
//
//  Unir, quitar y eliminar devoluciones (propuesta E, YAL-921): el dinero no se toca, la categoría sigue a la del gasto y
//  lo que se suelta queda como ingreso en «Reembolsos».
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Devoluciones · unir, quitar y eliminar", .serialized)
struct DevolucionesServiceTests {

    private typealias Escenario = MiParteDelGastoTests.Escenario
    private func dia(_ mes: Int, _ dia: Int) -> Date { MiParteDelGastoTests.dia(2026, mes, dia) }

    @Test("Enlazar: comparten unión, la devolución toma la categoría del gasto y se avisa si se pasa")
    func enlazar() throws {
        let e = try Escenario()
        let gasto = e.tx(-100, e.restaurantes, dia(3, 1))
        let (uno, dos) = (e.tx(30, e.reembolsos, dia(3, 2)), e.tx(90, nil, dia(3, 3)))
        try DevolucionesService.enlazar(uno, con: gasto, context: e.context)
        let bolsa = try #require(gasto.refundBagID)
        #expect(UUID(uuidString: bolsa) != nil && uno.refundBagID == bolsa)
        #expect(uno.subcategory === e.restaurantes && uno.category === e.restaurantes.category)
        #expect(uno.amount == 30)

        #expect(try DevolucionesService.resumen(de: gasto, sumando: dos, context: e.context).deMas == 20)
        try DevolucionesService.enlazar(dos, con: gasto, context: e.context)
        #expect(gasto.refundBagID == bolsa)
        #expect(try DevolucionesService.devoluciones(de: gasto, context: e.context) == [uno, dos])
        #expect(try DevolucionesService.gasto(de: dos, context: e.context) === gasto)
        // Repetirlo no cambia nada, ni la cuenta dos veces en la previsión.
        try DevolucionesService.enlazar(dos, con: gasto, context: e.context)
        #expect(try DevolucionesService.resumen(de: gasto, sumando: dos, context: e.context).devuelto == 120)
        #expect(!e.context.hasChanges)
    }

    @Test("Una devolución puede pasar a otro gasto")
    func cambiarDeGasto() throws {
        let e = try Escenario()
        let (cena, cine) = (e.tx(-100, e.restaurantes, dia(3, 1)), e.tx(-40, e.otra, dia(3, 2)))
        let yape = e.tx(30, e.reembolsos, dia(3, 3))
        try DevolucionesService.enlazar(yape, con: cena, context: e.context)
        try DevolucionesService.enlazar(yape, con: cine, context: e.context)
        #expect(try DevolucionesService.resumen(de: cena, context: e.context) == nil)
        #expect(try DevolucionesService.resumen(de: cine, context: e.context)?.miParte == 10)
        #expect(yape.subcategory === e.otra)
    }

    @Test("Ni transferencias, ni ajustes, ni gastos de grupo, ni con el signo cambiado")
    func loQueNoSeUne() throws {
        let e = try Escenario()
        let gasto = e.tx(-100, e.restaurantes, dia(3, 1)), yape = e.tx(30, e.reembolsos, dia(3, 2))
        let transferencia = e.tx(30, nil, dia(3, 2)); transferencia.transferPairID = "par"
        let ajuste = e.tx(30, nil, dia(3, 2)); ajuste.balanceAdjustmentType = InitialBalanceService.typeAdjustment
        let deGrupo = e.tx(-60, e.restaurantes, dia(3, 2)); deGrupo.splitExpenseID = "grupo"
        try e.context.save()
        for otra in [transferencia, ajuste, gasto] {
            #expect(throws: DevolucionesService.Fallo.noEsUnaDevolucion) {
                try DevolucionesService.enlazar(otra, con: gasto, context: e.context)
            }
        }
        for otro in [deGrupo, yape] {
            #expect(throws: DevolucionesService.Fallo.noEsUnGasto) {
                try DevolucionesService.enlazar(yape, con: otro, context: e.context)
            }
        }
        #expect(e.filas.allSatisfy { $0.refundBagID == nil })
    }

    @Test("Quitar de este gasto: ingreso en «Reembolsos», y el gasto recupera ese monto")
    func quitarUnion() throws {
        let e = try Escenario()
        let gasto = e.tx(-100, e.restaurantes, dia(3, 1)), yape = e.tx(30, e.reembolsos, dia(3, 2))
        try DevolucionesService.enlazar(yape, con: gasto, context: e.context)
        try DevolucionesService.quitarUnion(yape, context: e.context)
        #expect(yape.refundBagID == nil && yape.subcategory === e.reembolsos && yape.amount == 30)
        let flujo = e.flujo(MiParteDelGastoTests.mes(2026, 3), try e.ajuste())
        #expect(flujo.totalExpense == 100 && flujo.totalIncome == 30)
        // Quien no estaba unido no se toca.
        let suelta = e.tx(5, e.sueldo, dia(3, 4))
        try DevolucionesService.quitarUnion(suelta, context: e.context)
        #expect(suelta.subcategory === e.sueldo)
    }

    @Test("Eliminar solo el gasto deja las devoluciones en «Reembolsos»; con ellas, se va todo")
    func eliminarElGasto() throws {
        for alcance in [DevolucionesService.AlcanceDelBorrado.soloElGasto, .conSusDevoluciones] {
            let e = try Escenario()
            let gasto = e.tx(-100, e.restaurantes, dia(3, 1)), yape = e.tx(30, e.reembolsos, dia(3, 2))
            try DevolucionesService.enlazar(yape, con: gasto, context: e.context)
            try DevolucionesService.eliminar(gasto, alcance: alcance, context: e.context)
            let quedan = try e.context.fetch(FetchDescriptor<TransactionItem>())
            switch alcance {
            case .soloElGasto:
                #expect(quedan == [yape])
                #expect(yape.refundBagID == nil && yape.subcategory === e.reembolsos)
            case .conSusDevoluciones:
                #expect(quedan.isEmpty)
            }
        }
    }

    @Test("Eliminar una devolución devuelve el monto al gasto")
    func eliminarUnaDevolucion() throws {
        let e = try Escenario()
        let gasto = e.tx(-100, e.restaurantes, dia(3, 1))
        let (uno, dos) = (e.tx(30, e.reembolsos, dia(3, 2)), e.tx(25, e.reembolsos, dia(3, 3)))
        for yape in [uno, dos] { try DevolucionesService.enlazar(yape, con: gasto, context: e.context) }
        try DevolucionesService.eliminarDevolucion(uno, context: e.context)
        #expect(try DevolucionesService.resumen(de: gasto, context: e.context)?.miParte == 75)
        #expect(gasto.amount == -100)
    }

    @Test("`TransactionService`: la categoría arrastra a las devoluciones, y borrar un gasto las suelta")
    func porElServicioDeRegistros() throws {
        let e = try Escenario()
        let servicio = TransactionService.shared
        servicio.setContext(e.context)
        let gasto = e.tx(-100, e.restaurantes, dia(3, 1)), yape = e.tx(30, e.reembolsos, dia(3, 2))
        try servicio.linkRefund(yape, to: gasto)
        try servicio.bulkUpdateSubcategory([gasto], subcategory: e.otra)
        #expect(yape.subcategory === e.otra && yape.category === e.otra.category)

        // Borrados juntos, se van los dos; solo el gasto, la devolución queda como ingreso.
        try servicio.delete(gasto)
        #expect(yape.refundBagID == nil && yape.subcategory === e.reembolsos)
        let otroGasto = e.tx(-50, e.restaurantes, dia(3, 5))
        try servicio.linkRefund(yape, to: otroGasto)
        try servicio.deleteMultiple([otroGasto, yape])
        #expect(try e.context.fetchCount(FetchDescriptor<TransactionItem>()) == 0)
    }

    @Test("«Reembolsos» se encuentra con el nombre de otro idioma; sin ella, queda sin categoría y sigue siendo ingreso")
    func reembolsosEnOtroIdioma() throws {
        let e = try Escenario()
        e.reembolsos.name = L10n.Subcategory.refunds == "Refunds" ? "Reembolsos" : "Refunds"
        try e.context.save()
        #expect(try DevolucionesService.subcategoriaDeReembolsos(context: e.context) === e.reembolsos)
        e.reembolsos.name = "Otra cosa"
        try e.context.save()
        #expect(try DevolucionesService.subcategoriaDeReembolsos(context: e.context) == nil)
        let gasto = e.tx(-100, e.restaurantes, dia(3, 1)), yape = e.tx(30, nil, dia(3, 2))
        try DevolucionesService.enlazar(yape, con: gasto, context: e.context)
        try DevolucionesService.quitarUnion(yape, context: e.context)
        #expect(yape.category == nil && TransactionClassificationLogic.isIncome(yape))
    }
}
