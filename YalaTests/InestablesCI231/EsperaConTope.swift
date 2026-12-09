//
//  EsperaConTope.swift
//  YalaTests / InestablesCI231
//
//  Pruebas inestables del CI de 2.3.1 (7-dic-2026). Tres suites caían en el CI y pasaban al repetirlas porque esperaban a
//  un reloj (250 y 400 ms) o contaban vueltas de un hilo cuyo ritmo depende de la carga del runner. Una prueba que espera
//  lo hace a una CONDICIÓN, con un tope de reloj holgado que solo sirve para no colgarse: en una máquina cargada se tarda
//  más en llegar, pero se llega a lo mismo.
//

import Foundation

enum EsperaConTope {

    /// Espera a que `condicion` se cumpla, mirándola cada `paso`, como mucho `tope`. Devuelve si se cumplió: el `false`
    /// lo afirma quien llama, con su mensaje. El tope es de reloj y no de vueltas: con la máquina cargada cada vuelta
    /// tarda más, y un tope de vueltas se estiraba o se encogía con ella.
    @MainActor
    static func hasta(
        tope: Duration = .seconds(30),
        paso: Duration = .milliseconds(5),
        _ condicion: () -> Bool
    ) async -> Bool {
        let reloj = ContinuousClock()
        let limite = reloj.now + tope
        while !condicion() {
            guard reloj.now < limite else { return condicion() }
            do {
                try await Task.sleep(for: paso)
            } catch {
                return condicion()
            }
        }
        return true
    }
}
