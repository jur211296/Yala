//
//  CifraGrandeStore.swift
//  Yala
//
//  Qué cifra eligió la persona ver en grande (YAL-24). Una sola preferencia para toda la app: el Panel y las pestañas de
//  Estadísticas la leen de aquí, así que cambiarla en un sitio la cambia en todos a la vez. Vive en este dispositivo y no
//  viaja por la sincronización de preferencias.
//

import Foundation
import Observation

@MainActor
@Observable
final class CifraGrandeStore {

    static let shared = CifraGrandeStore()

    enum Keys {
        static let elegida = "cifraGrande.elegida"
        /// Toda clave de este fichero: «Vaciar datos» las borra (`DataWipeService.removeUserPreferenceKeys`).
        static let all = [elegida]
    }

    private let defaults: UserDefaults

    private(set) var elegida: CifraGrande

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        elegida = Self.leer(defaults)
    }

    func elegir(_ cifra: CifraGrande) {
        guard cifra != elegida else { return }
        elegida = cifra
        defaults.set(cifra.rawValue, forKey: Keys.elegida)
    }

    /// Si una opción del menú es la elegida. Encenderla la elige; apagarla no hace nada, porque siempre hay una.
    /// Es un subíndice para que cada `Toggle` del menú tenga su enlace (`$store[esElegida: .saldo]`).
    subscript(esElegida cifra: CifraGrande) -> Bool {
        get { elegida == cifra }
        set {
            guard newValue, cifra != elegida else { return }
            DS.Haptic.selection()
            elegir(cifra)
        }
    }

    /// Vuelve a leer del disco. La llama «Vaciar datos» tras borrar la clave, con la app aún abierta.
    func reloadFromDisk() {
        elegida = Self.leer(defaults)
    }

    /// Sin nada guardado, o con un valor que esta versión no conoce, la de fábrica.
    private static func leer(_ defaults: UserDefaults) -> CifraGrande {
        defaults.string(forKey: Keys.elegida).flatMap(CifraGrande.init(rawValue:)) ?? .deFabrica
    }
}
