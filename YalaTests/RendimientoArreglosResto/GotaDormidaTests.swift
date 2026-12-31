//
//  GotaDormidaTests.swift
//  YalaTests / RendimientoArreglosResto (YAL-913, lote 6)
//
//  La Gota del «+» se duerme a los 10 s sin toques: termina la respiración, cierra los ojos y deja de dibujarse. El primer
//  toque la despierta. Con «Reducir movimiento» no cambia nada.
//

import SwiftUI
import Testing

@testable import Yala

@Suite("Arreglos del resto · la Gota se duerme")
@MainActor
struct GotaDormidaTests {

    private func hora(_ segundo: Double) -> Date { Date(timeIntervalSinceReferenceDate: segundo) }

    @Test("Son 10 segundos sin toques")
    func diezSegundos() {
        #expect(MascotaReglas.sinToquesParaDormir == 10)
    }

    @Test("Se duerme al acabar la respiración, sin cortar un saltito y sin pasarse de 5 s")
    func horaDeDormir_finDelCiclo() {
        for decima in 0..<3_600 {
            let ahora = hora(Double(decima) / 10)
            let duerme = VigiliaDeLaGota.horaDeDormir(desde: ahora)
            #expect(duerme >= ahora)
            #expect(duerme.timeIntervalSince(ahora) <= 5.001)
            let t = duerme.timeIntervalSinceReferenceDate
            let salto = MascotaPose.fraccion(t + 0.0001, MascotaPose.saltoViva) * MascotaPose.saltoViva
            #expect(salto >= MascotaPose.duracionSaltoViva, "corta un saltito en \(t)")
        }
    }

    @Test("Dormida, la línea de tiempo se acaba; despierta, no")
    func compas_seAcaba() throws {
        let duerme = VigiliaDeLaGota.horaDeDormir(desde: hora(1_200))
        let entradas = Array(CompasDeLaGotaViva(vigilia: .init(duerme: duerme))
            .entries(from: hora(1_200), mode: .normal).prefix(1_000))
        #expect(entradas.count < 100)
        let ultima = try #require(entradas.last)
        #expect(ultima == duerme.addingTimeInterval(VigiliaDeLaGota.transicion))
        #expect(zip(entradas, entradas.dropFirst()).allSatisfy { $0 < $1 })

        // Pedida ya dormida (la página se repinta), un solo dibujo: el de los ojos cerrados.
        let despues = Array(CompasDeLaGotaViva(vigilia: .init(duerme: duerme))
            .entries(from: ultima.addingTimeInterval(60), mode: .normal).prefix(10))
        #expect(despues.count == 1)

        #expect(Array(CompasDeLaGotaViva().entries(from: hora(1_200), mode: .normal).prefix(1_000)).count == 1_000)
    }

    @Test("Dormida está quieta, en su sitio y con los ojos cerrados")
    func pose_dormida() {
        let duerme = VigiliaDeLaGota.horaDeDormir(desde: hora(1_200))
        let vigilia = VigiliaDeLaGota(duerme: duerme)
        let dormida = vigilia.pose(en: duerme.addingTimeInterval(1))
        #expect(dormida.ojosEscalaY <= MascotaPose.ojosCerrados + 0.001)
        #expect(dormida.desplazamientoY == 0)
        #expect(dormida.cuerpoEscalaX == 1 && dormida.cuerpoEscalaY == 1)
        // Un minuto después, aunque tocara un saltito, es la misma.
        for segundo in 1..<60 {
            #expect(vigilia.pose(en: duerme.addingTimeInterval(Double(segundo))) == dormida)
        }
    }

    @Test("Hasta que se duerme se mueve como siempre, y al despertar acaba igual que si no hubiera dormido")
    func pose_despierta() {
        let duerme = VigiliaDeLaGota.horaDeDormir(desde: hora(1_200))
        for t in stride(from: 1_190.0, to: duerme.timeIntervalSinceReferenceDate, by: 0.1) {
            #expect(VigiliaDeLaGota(duerme: duerme).pose(en: hora(t)) == MascotaPose.vivaDelMas(segundo: t))
        }
        let desperto = hora(2_000)
        let vigilia = VigiliaDeLaGota(duerme: nil, desperto: desperto)
        #expect(vigilia.pose(en: desperto).ojosEscalaY <= MascotaPose.ojosCerrados + 0.001)
        #expect(vigilia.pose(en: hora(2_001)) == MascotaPose.vivaDelMas(segundo: 2_001))
    }

    @Test("La vigía: sin toques se duerme, un toque la despierta y volver a esperar la duerme otra vez")
    func vigia_duermeYDespierta() async throws {
        let vigia = VigiaDeLaGota(sinToques: 0.05)
        vigia.empezar()
        #expect(vigia.vigilia == VigiliaDeLaGota())
        try await esperar { vigia.vigilia.duerme != nil }

        let duerme = try #require(vigia.vigilia.duerme)
        vigia.tocaron(ahora: duerme.addingTimeInterval(30))
        #expect(vigia.vigilia == VigiliaDeLaGota(duerme: nil, desperto: duerme.addingTimeInterval(30)))
        vigia.parar()

        vigia.empezar()
        try await esperar { vigia.vigilia.duerme != nil }
        // Tocada antes de cerrar los ojos: sigue como estaba, sin abrirlos.
        let pronto = try #require(vigia.vigilia.duerme)
        vigia.tocaron(ahora: pronto.addingTimeInterval(-0.01))
        #expect(vigia.vigilia == VigiliaDeLaGota())
        vigia.parar()
    }

    @Test("Un toque con la Gota despierta no cambia nada que se pinte, y aplaza el sueño")
    func vigia_toqueDespierta() async throws {
        let vigia = VigiaDeLaGota(sinToques: 0.2)
        // Seguidos, sin soltar el hilo: la espera no puede vencer entre los dos.
        vigia.empezar()
        vigia.tocaron(ahora: Date.now.addingTimeInterval(60))
        #expect(vigia.vigilia == VigiliaDeLaGota())
        try await Task.sleep(for: .milliseconds(500))
        #expect(vigia.vigilia.duerme == nil, "se durmió contando desde antes del toque")
        vigia.parar()
    }

    private func esperar(_ condicion: () -> Bool) async throws {
        for _ in 0..<200 where !condicion() { try await Task.sleep(for: .milliseconds(20)) }
        #expect(condicion())
    }
}
