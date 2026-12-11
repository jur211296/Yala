//
//  PresupuestosIAServicio.swift
//  Yala
//
//  Presupuestos y avisos con IA 2.4, lote 3 (puntos 6, 7 y 10): cuándo se le pregunta a la IA. Sin Pro NO se llama al
//  servidor (P1); sin el permiso de IA de Estadísticas tampoco. Mientras el gateway no tenga la tarea desplegada, el
//  fallo (404/400 de tarea desconocida, red, lo que sea) es «aún no disponible» y no rompe nada: lo calculado sigue.
//

import Foundation

/// Quién contesta. En producción, `InsightsLLMService`; en XCUITest, la respuesta simulada de la semilla; en los tests,
/// un doble que cuenta las llamadas.
protocol ClienteSugerenciasPresupuesto {
    func pedir(_ peticion: PresupuestosIAPeticion) async throws -> PresupuestosIARespuesta
}

struct ClienteSugerenciasEnVivo: ClienteSugerenciasPresupuesto {
    func pedir(_ peticion: PresupuestosIAPeticion) async throws -> PresupuestosIARespuesta {
        try await InsightsLLMService.shared.generateBudgetSuggestions(peticion)
    }
}

/// Lo que enseña la parte de IA de la tarjeta o de «Presupuestos para ti».
enum EstadoSugerenciasIA: Equatable {
    /// Sin Pro: la línea discreta hacia Pro. No se llamó al servidor.
    case sinPro
    /// Sin el permiso de IA de Estadísticas: no se llamó.
    case sinPermiso
    case cargando
    /// Lo que propuso la IA (puede ser nada) y su frase de consejero.
    case listo([SugerenciaIA], consejo: String?)
    /// La IA no contestó (tarea aún sin desplegar, sin red, error): se dice y se ofrece reintentar.
    case noDisponible
}

enum PresupuestosIAPuerta {
    /// La única decisión de si se llama a la IA. Sin Pro, nunca.
    static func estadoSinLlamar(esPro: Bool, conPermiso: Bool, hayCandidatas: Bool) -> EstadoSugerenciasIA? {
        guard esPro else { return .sinPro }
        guard conPermiso else { return .sinPermiso }
        guard hayCandidatas else { return .listo([], consejo: nil) }
        return nil
    }
}

@MainActor
@Observable
final class PresupuestosIAServicio {
    private(set) var estado: EstadoSugerenciasIA = .cargando

    @ObservationIgnored private let cliente: ClienteSugerenciasPresupuesto

    init(cliente: ClienteSugerenciasPresupuesto? = nil) {
        self.cliente = cliente ?? Self.clientePorDefecto()
    }

    static func clientePorDefecto() -> ClienteSugerenciasPresupuesto {
        #if DEBUG
        if let escenario = PresupuestosIASiembra.escenarioActivo {
            return ClienteSugerenciasSimulado(escenario: escenario)
        }
        #endif
        return ClienteSugerenciasEnVivo()
    }

    func cargar(candidatas: [CandidataPresupuesto], esPro: Bool, conPermiso: Bool, enLaNube: Bool,
                idioma idiomaPedido: String? = nil) async {
        let idioma = idiomaPedido ?? AIPromptLanguage.current
        if let sinLlamar = PresupuestosIAPuerta.estadoSinLlamar(
            esPro: esPro, conPermiso: conPermiso, hayCandidatas: !candidatas.isEmpty) {
            estado = sinLlamar
            return
        }
        estado = .cargando
        do {
            let respuesta = try await cliente.pedir(
                PresupuestosIAPeticion.armar(candidatas, enLaNube: enLaNube, idioma: idioma))
            let consejo = respuesta.advice?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            estado = .listo(PresupuestosIARespuestaLogica.sugerencias(respuesta, candidatas: candidatas),
                            consejo: consejo.isEmpty ? nil : consejo)
        } catch {
            #if DEBUG
            print("PresupuestosIAServicio: Error: \(error)")
            #endif
            estado = .noDisponible
        }
    }
}
