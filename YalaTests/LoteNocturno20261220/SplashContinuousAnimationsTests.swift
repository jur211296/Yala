//
//  SplashContinuousAnimationsTests.swift
//  YalaTests / LoteNocturno20261220
//
//  YAL-518 · Las partículas de la pantalla de inicio seguían animándose con Yala ya abierta (5 de 24 aperturas): si la
//  pantalla se iba justo cuando terminaba la espera de 800 ms, la tarea ya había salido del `sleep`, la cancelación
//  llegaba tarde y se creaba un temporizador de 20 Hz que nadie paraba. Aquí la carrera se reproduce con una espera que
//  termina BIEN mientras la vista se va.
//

import Foundation
import Testing

@testable import Yala

@Suite("Lote nocturno 20-dic · YAL-518 · las partículas del splash se paran", .serialized)
@MainActor
struct SplashContinuousAnimationsTests {

    @Test("MUTACIÓN: la espera termina bien justo cuando la vista se va ⇒ no arranca nada")
    func waitEndsAsTheViewLeaves_startsNothing() async {
        let animations = SplashContinuousAnimations()
        animations.begin()
        var started = false
        animations.scheduleEntrance(wait: {
            // La vista se va mientras la tarea espera; la espera vuelve sin lanzar, como el `sleep` que ya había terminado.
            animations.stop()
        }, start: {
            started = true
            animations.startTicker(interval: 0.05) {}
        })
        await animations.entranceTask?.value

        #expect(!started, "la entrada arrancó las animaciones con la vista ya ida")
        #expect(!animations.isTicking, "quedó un temporizador vivo")
    }

    @Test("control: sin irse la vista, la entrada arranca el temporizador, y la parada lo invalida")
    func withoutLeaving_startsTheTicker_andStopInvalidatesIt() async {
        let animations = SplashContinuousAnimations()
        animations.begin()
        var started = false
        animations.scheduleEntrance(wait: {}, start: {
            started = true
            animations.startTicker(interval: 0.05) {}
        })
        await animations.entranceTask?.value
        #expect(started)
        #expect(animations.isTicking)

        animations.stop()
        #expect(!animations.isTicking)
        #expect(animations.timer == nil)
    }

    @Test("si la vista se va durante la espera, la entrada se cancela y no arranca")
    func leavingDuringTheWait_cancelsTheEntrance() async {
        let animations = SplashContinuousAnimations()
        animations.begin()
        var started = false
        animations.scheduleEntrance(wait: { try await Task.sleep(for: .seconds(30)) }, start: { started = true })
        let task = animations.entranceTask
        animations.stop()
        await task?.value
        #expect(!started)
        #expect(!animations.isTicking)
    }

    @Test("con la parada puesta no se crea temporizador, y volver a aparecer lo permite otra vez")
    func stoppedRefusesTheTicker_untilTheViewAppearsAgain() {
        let animations = SplashContinuousAnimations()
        animations.stop()
        animations.startTicker(interval: 0.05) {}
        #expect(!animations.isTicking)

        animations.begin()
        animations.startTicker(interval: 0.05) {}
        #expect(animations.isTicking)
        animations.stop()
        #expect(!animations.isTicking)
    }
}
