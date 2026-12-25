//
//  CobrosIdenticosTests.swift
//  YalaTests
//
//  «¿Son el mismo gasto?» con varios cobros idénticos en pocos días: lo que la persona confirmó no se vuelve a preguntar, se
//  conteste en el orden que se conteste (card YAL-742). Datos inventados.
//

import Foundation
import Testing

@testable import Yala

@MainActor
@Suite
struct CobrosIdenticosTests {

    private typealias T = ConciliacionIAMotorTests
    private typealias Motor = ConciliadorMotor

    /// Recorre todas las formas de contestar y comprueba cada paso. Devuelve cuántos finales hay.
    private func recorrer(_ r: Motor.Resultado, _ dichas: [Motor.Pregunta: Motor.Respuesta] = [:]) -> Int {
        let ahora = Motor.responder(dichas, en: r, calendar: T.calendario)
        let unidas = Set(ahora.coinciden.map { Motor.Pregunta(banco: $0.banco.id, yala: $0.yala.id) })
        let preguntas = ahora.posibles.map(\.pregunta)
        for (pregunta, respuesta) in dichas {
            #expect(!preguntas.contains(pregunta), "Vuelve a preguntar \(pregunta) tras \(dichas)")
            if respuesta == .esElMismo { #expect(unidas.contains(pregunta), "Se pierde el «Sí» de \(pregunta) tras \(dichas)") }
        }
        // Cada cobro y cada registro, en un solo sitio.
        let cobros = ahora.coinciden.map(\.banco.id) + ahora.faltan.map(\.id) + ahora.posibles.map(\.banco.id)
        #expect(Set(cobros).count == cobros.count && cobros.count == r.posibles.count + r.faltan.count)
        guard let primera = preguntas.first else { return 1 }
        // La tarjeta enseña una a la vez: siempre la primera.
        return [Motor.Respuesta.esElMismo, .aparte].reduce(0) { total, respuesta in
            total + recorrer(r, dichas.merging([primera: respuesta]) { _, nueva in nueva })
        }
    }

    // Mutante: aplicar las respuestas en el orden de las preguntas, como antes → un «Sí» se vuelve a preguntar.
    // Los dos primeros son los casos en los que fallaba: cuatro cobros, tres registros y tres «No» cruzados.
    @Test("Cobros y registros iguales, contestados de todas las formas: ningún «Sí» se vuelve a preguntar")
    func todosLosCaminos() {
        // Entre 3 y 5 días después: cualquier cobro puede ser cualquier registro, y ninguno se une solo.
        for (cobros, registros) in [([11, 12, 11, 11], [7, 7, 6]), ([10, 9, 11, 9], [6, 6, 6]),
                                    ([8, 8, 8], [3, 4, 5]), ([8, 8, 9], [4, 5, 5]), ([8, 9, 9], [4, 4, 5])] {
            let r = T.conciliar(zip(1..., cobros).map { T.b($0, $1, -20, "YAPE \($0)") },
                                zip(["a", "b", "c"], registros).map { T.y($0, $1, -20, "Taxi") })
            #expect(r.posibles.count == 3)
            #expect(recorrer(r) > 3)
        }
    }

    @Test("Un «Sí» sobre un registro que otra pregunta tenía tomado se respeta, y esa otra busca uno libre")
    func elSiMandaSobreLasPreguntas() {
        let r = T.conciliar([T.b(1, 8, -20, "YAPE A"), T.b(2, 8, -20, "YAPE B")], [T.y("a", 5, -20, "Taxi"), T.y("b", 4, -20, "Taxi")])
        #expect(Set(r.posibles.map(\.pregunta)) == [.init(banco: 1, yala: "a"), .init(banco: 2, yala: "b")])
        let dicho = T.responder([(1, "b", .esElMismo)], r)
        #expect(dicho.coinciden.map(\.yala.id) == ["b"])
        #expect(dicho.posibles.map(\.pregunta) == [.init(banco: 2, yala: "a")])
        #expect(Motor.cuadra(dicho.saldoBanco, r.saldoBanco) && Motor.cuadra(dicho.saldoYala, r.saldoYala))
    }
}
