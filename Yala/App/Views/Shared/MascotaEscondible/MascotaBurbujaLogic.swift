//
//  MascotaBurbujaLogic.swift
//  Yala
//
//  Cuándo la mascota cuenta en el Panel que se la puede esconder (card YAL-815; Jürgen, 28-dic-2026): una primera vez, y
//  una segunda y última a los 7 días si nunca la escondió. Pura y con el reloj por fuera, para poder probarla.
//

import SwiftUI

/// Los dos avisos, en su orden.
enum MascotaAviso: Equatable {
    /// Qué hace al tocarla y cómo esconderla.
    case primero
    /// Solo cómo esconderla. Después de este, ninguno más.
    case segundo
}

/// Lo que el teléfono recuerda de los avisos. Cada campo tiene su clave (`MascotaBurbujaLogic`).
struct MascotaBurbujaMemoria: Equatable {
    /// Cuántos se mostraron.
    var mostradas = 0
    /// Cuándo se mostró el primero, en segundos desde 1970; 0 si aún no.
    var primeraVez: Double = 0
    /// La escondió alguna vez, desde cualquier pantalla o con VoiceOver: ya sabe hacerlo.
    var escondidaAlgunaVez = false
    /// Está escondida ahora. Cuenta igual: quien ya la tenía así al actualizar no necesita el aviso.
    var escondida = false
}

enum MascotaBurbujaLogic {
    /// Todas en el teléfono; «Vaciar mis datos» las borra junto a `MascotaEscondibleLogic.clave`.
    static let claveMostradas = "mascotaBurbujasMostradas"
    static let clavePrimeraVez = "mascotaBurbujaPrimeraVez"
    static let claveEscondidaAlgunaVez = "mascotaEscondidaAlgunaVez"

    static let espera: TimeInterval = 7 * 24 * 60 * 60

    /// El aviso que toca, o `nil`.
    static func aviso(_ memoria: MascotaBurbujaMemoria, ahora: Date) -> MascotaAviso? {
        guard !memoria.escondida, !memoria.escondidaAlgunaVez else { return nil }
        switch memoria.mostradas {
        case 0:
            return .primero
        case 1:
            return ahora.timeIntervalSince1970 - memoria.primeraVez >= espera ? .segundo : nil
        default:
            return nil
        }
    }

    /// Lo que se recuerda al mostrarlo: se cuenta cuando sale, no cuando se cierra.
    static func alMostrar(_ aviso: MascotaAviso, _ memoria: MascotaBurbujaMemoria, ahora: Date) -> MascotaBurbujaMemoria {
        var nueva = memoria
        switch aviso {
        case .primero:
            nueva.mostradas = 1
            nueva.primeraVez = ahora.timeIntervalSince1970
        case .segundo:
            nueva.mostradas = 2
        }
        return nueva
    }

    /// ¿La persona está viendo la mascota en el Panel? Las seis páginas de la raíz siguen montadas, así que no lo dice el
    /// `onAppear`. Con Primeros pasos a medias nada enseña consejos (acuerdo de Jürgen del 19-nov-2026).
    static func seVe(enElPanel: Bool, paginaVisible: Bool, fase: ScenePhase, tapada: Bool, primerosPasos: Bool) -> Bool {
        enElPanel && paginaVisible && fase == .active && !tapada && !primerosPasos
    }
}

extension EnvironmentValues {
    /// Aquí la mascota puede contar que se la puede esconder: solo el Panel lo enciende.
    @Entry var mascotaAvisaAqui = false
}

/// El reloj y el permiso de los avisos. Bajo `-uitest` se callan, como las demás guías, para no tapar lo que cada prueba
/// busca; `-uitest-mascota-burbuja <días>` los enciende y adelanta el reloj esos días.
enum MascotaBurbujaReloj {
    static func ahora() -> Date { Date().addingTimeInterval(Double(diasDePrueba ?? 0) * 24 * 60 * 60) }

    static var permitidos: Bool { !UITestHooks.isActive || diasDePrueba != nil }

    private static var diasDePrueba: Int? {
        #if DEBUG
        let argumentos = ProcessInfo.processInfo.arguments
        guard let i = argumentos.firstIndex(of: "-uitest-mascota-burbuja"), argumentos.indices.contains(i + 1) else {
            return nil
        }
        return Int(argumentos[i + 1])
        #else
        return nil
        #endif
    }
}
