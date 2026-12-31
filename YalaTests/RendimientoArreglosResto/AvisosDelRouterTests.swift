//
//  AvisosDelRouterTests.swift
//  YalaTests / RendimientoArreglosResto (YAL-913, lote 5)
//
//  Volver al Panel ya no despierta a quien escucha al router si no hay nada en cola. Los avisos y las ofertas que
//  esperaban a su pantalla siguen saliendo.
//

import Foundation
import Testing

@testable import Yala

@Suite("Arreglos del resto · los avisos del router siguen saliendo", .serialized)
@MainActor
struct AvisosDelRouterTests {

    private func limpio() -> AppRouter {
        let router = AppRouter.shared
        router._testReset()
        return router
    }

    @Test("Sin nada en cola, una pantalla lista no avisa a nadie")
    func colaVacia_noAvisa() {
        let router = limpio()
        let antes = router.revision
        router.markReady(.panel, in: nil)
        #expect(router.revision == antes)
    }

    @Test("Una oferta que esperaba a su pantalla sale en cuanto la pantalla está lista")
    func ofertaEnCola_sale() {
        let router = limpio()
        router.enqueue(.presentMilestoneUpgrade(10))
        #expect(router.drainNext(for: .mainTab, in: nil) == nil, "sale sin su pantalla")

        let antes = router.revision
        router.markReady(.mainTab, in: nil)
        #expect(router.revision > antes, "nadie se entera de que ya puede salir")
        #expect(router.drainNext(for: .mainTab, in: nil)?.id == "milestone:10")
    }

    @Test("Con un aviso de OTRA pantalla en cola también avisa: puede estar cediéndole el turno")
    func avisoDeOtro_avisa() {
        let router = limpio()
        router.enqueue(.presentMilestoneUpgrade(10))
        let antes = router.revision
        router.markReady(.panel, in: nil)
        #expect(router.revision > antes)
    }

    @Test("Un aviso que llega con la pantalla ya lista avisa como siempre")
    func avisoNuevo_conLaPantallaLista() {
        let router = limpio()
        router.markReady(.mainTab, in: nil)
        let antes = router.revision
        router.enqueue(.presentMilestoneUpgrade(25))
        #expect(router.revision > antes)
        #expect(router.drainNext(for: .mainTab, in: nil)?.id == "milestone:25")
    }
}
