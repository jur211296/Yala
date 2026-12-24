//
//  ConciliadorEspera.swift
//  Yala
//
//  Comparar es casi instantáneo y sin una espera los gestos de los tres últimos pasos de «Conciliar con tu banco» no se
//  ven. Cada uno dura al menos 0,8 s, 2,4 s en total como mucho (decisión de Jürgen del 22-dic-2026, card YAL-725). Lo que
//  un paso ya tardó cuenta: si pasó de 0,8 s, no se añade nada. Detrás, el gesto de «lo hizo» se ve otros 0,8 s antes del
//  resultado (card YAL-732), salvo con «Reducir movimiento», donde no hay gesto que ver.
//
//  Quién manda es la pantalla: `ConciliadorLecturaView` avisa de que se ve con la Gota (`entra`) y de que se fue (`sale`).
//  Sin eso no hay espera. Así, con la mascota apagada, al cerrar la hoja o en las pruebas del modelo todo va como siempre.
//  Tampoco la hay si la lectura no salió entera: un error se enseña al momento.
//

import Foundation

@MainActor
final class ConciliadorEspera {
    static let shared = ConciliadorEspera()

    /// Lo que dura como poco cada uno de los tres últimos pasos.
    nonisolated static let minimoPorPaso: Duration = .milliseconds(800)
    /// Cada cuánto se mira si la persona salió.
    nonisolated static let tramo: Duration = .milliseconds(50)

    private var aLaVista: Set<UUID> = []
    private var sinGestoFinal: Set<UUID> = []
    private let ahora: () -> ContinuousClock.Instant
    private let dormir: (Duration) async throws -> Void

    init(ahora: @escaping () -> ContinuousClock.Instant = { ContinuousClock.now },
         dormir: @escaping (Duration) async throws -> Void = { try await Task.sleep(for: $0) }) {
        self.ahora = ahora
        self.dormir = dormir
    }

    func entra(_ id: UUID, reducirMovimiento: Bool = false) {
        aLaVista.insert(id)
        if reducirMovimiento { sinGestoFinal.insert(id) } else { sinGestoFinal.remove(id) }
    }
    func sale(_ id: UUID) {
        aLaVista.remove(id)
        sinGestoFinal.remove(id)
    }

    /// Los tres últimos pasos de una lectura. Se pide al terminar de leer.
    func pasos(de id: UUID, desenlace: Importar24Logica.Desenlace) -> Pasos {
        var completa = false
        if case .completo = desenlace { completa = true }
        return Pasos(espera: self, id: id, completa: completa, inicio: ahora())
    }

    @MainActor
    final class Pasos {
        private let espera: ConciliadorEspera
        private let id: UUID
        private let completa: Bool
        private var inicio: ContinuousClock.Instant

        fileprivate init(espera: ConciliadorEspera, id: UUID, completa: Bool, inicio: ContinuousClock.Instant) {
            self.espera = espera
            self.id = id
            self.completa = completa
            self.inicio = inicio
        }

        /// Espera lo que le falte al paso en curso para llegar al mínimo y empieza a contar el siguiente.
        func completar() async {
            let fin = inicio.advanced(by: ConciliadorEspera.minimoPorPaso)
            while completa, espera.aLaVista.contains(id), !Task.isCancelled {
                let falta = espera.ahora().duration(to: fin)
                guard falta > .zero else { break }
                do {
                    try await espera.dormir(min(falta, ConciliadorEspera.tramo))
                } catch {
                    break
                }
            }
            inicio = espera.ahora()
        }

        /// El «lo hizo» del final, con el mismo mínimo que un paso. Con «Reducir movimiento» no se espera.
        func gestoFinal() async {
            guard !espera.sinGestoFinal.contains(id) else { return }
            await completar()
        }
    }
}
