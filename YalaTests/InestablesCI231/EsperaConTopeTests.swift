//
//  EsperaConTopeTests.swift
//  YalaTests / InestablesCI231
//
//  La espera que usan `FotoWidgetPorEtapasTests`, `PanelVueltaSinRecalcularTests` y el caso del loop que muere tarde de
//  `GroupsSyncClientTests`: tiene que devolver en cuanto la condición se cumple, ver un cambio que hace otra tarea y
//  rendirse al tope sin colgar la prueba.
//

import Foundation
import Testing

@Suite("Pruebas inestables 2.3.1 · espera a una condición con tope")
@MainActor
struct EsperaConTopeTests {

    @Test func conLaCondicionYaCumplida_vuelveSinEsperar() async {
        let reloj = ContinuousClock()
        let inicio = reloj.now
        let cumplida = await EsperaConTope.hasta(tope: .seconds(30)) { true }
        #expect(cumplida)
        #expect(reloj.now - inicio < .seconds(5), "esperó con la condición ya cumplida")
    }

    @Test func veElCambioQueHaceOtraTarea() async {
        var hecho = false
        let otra = Task { @MainActor in
            await Task.yield()
            hecho = true
        }
        let cumplida = await EsperaConTope.hasta(tope: .seconds(30)) { hecho }
        await otra.value
        #expect(cumplida)
    }

    @Test func alTope_devuelveFalsoSinColgarse() async {
        let reloj = ContinuousClock()
        let inicio = reloj.now
        let cumplida = await EsperaConTope.hasta(tope: .milliseconds(50)) { false }
        #expect(!cumplida)
        #expect(reloj.now - inicio >= .milliseconds(50), "se rindió antes del tope")
        #expect(reloj.now - inicio < .seconds(10), "no se rindió al tope")
    }

    /// La condición que se cumple justo al vencer el tope cuenta: se mira una última vez antes de rendirse.
    @Test func laCondicionCumplidaAlVencer_cuenta() async {
        let reloj = ContinuousClock()
        let vence = reloj.now + .milliseconds(30)
        let cumplida = await EsperaConTope.hasta(tope: .milliseconds(30), paso: .milliseconds(40)) { reloj.now >= vence }
        #expect(cumplida)
    }
}
