//
//  CifraGrandeStore.swift
//  Yala
//
//  Qué cifra eligió la persona ver en grande (YAL-24). Una sola preferencia para toda la app: el Panel y las pestañas de
//  Estadísticas la leen de aquí, así que cambiarla en un sitio la cambia en todos a la vez. Desde YAL-881 viaja con las
//  demás preferencias (`PrefSyncKey.mainFigure`): los otros teléfonos y la web enseñan la misma.
//

import Foundation
import Observation

@MainActor
@Observable
final class CifraGrandeStore {

    static let shared = CifraGrandeStore()

    enum Keys {
        static let elegida = "cifraGrande.elegida"
        /// Lo elegido cuando se guardaba solo en este teléfono ya se subió, llegó lo de la cuenta o no había nada.
        static let subida = "cifraGrande.subida"
        /// Toda clave de este fichero: «Vaciar datos» las borra (`DataWipeService.removeUserPreferenceKeys`).
        static let all = [elegida, subida]
    }

    private let defaults: UserDefaults
    /// Con un almacén de prueba no se encola ninguna preferencia (como `AppPreferences.publishesToSync`).
    private let publishesToSync: Bool

    private(set) var elegida: CifraGrande

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        publishesToSync = defaults === UserDefaults.standard
        elegida = Self.leer(defaults)
    }

    func elegir(_ cifra: CifraGrande) {
        guard cifra != elegida else { return }
        elegida = cifra
        guard publishesToSync else {
            defaults.set(cifra.rawValue, forKey: Keys.elegida)
            return
        }
        PreferenceSyncService.shared.set(string: cifra.rawValue, forKey: Keys.elegida)
        // Sin sesión en la nube no salió nada: `uploadOnce` la sube cuando la haya.
        defaults.set(PreferenceSyncService.shared.canPublish, forKey: Keys.subida)
    }

    /// Otro aparato, o la web, eligió otra. Ya está en la cuenta: subir la de aquí pisaría un cambio más nuevo.
    func adoptRemoteValue() {
        defaults.set(true, forKey: Keys.subida)
        reloadFromDisk()
    }

    /// Una vez por teléfono, al arrancar: sube la que se eligió cuando se guardaba solo aquí. Sin destino a mano no marca nada
    /// y lo intenta en el siguiente arranque. Molde: `TagOrderUpload`.
    static func uploadOnce(defaults: UserDefaults = .standard, canPublish: Bool, publish: (String) -> Void) {
        guard !defaults.bool(forKey: Keys.subida) else { return }
        if let saved = defaults.string(forKey: Keys.elegida).flatMap(CifraGrande.init(rawValue:)) {
            guard canPublish else { return }
            publish(saved.rawValue)
        }
        defaults.set(true, forKey: Keys.subida)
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

    /// Vuelve a leer del disco. La llaman «Vaciar datos» y las altas solo-grupos tras borrar la clave, con la app aún abierta.
    /// Solo asigna si cambia: una asignación igual repintaría.
    func reloadFromDisk() {
        let guardada = Self.leer(defaults)
        if guardada != elegida { elegida = guardada }
    }

    /// Sin nada guardado, o con un valor que esta versión no conoce, la de fábrica.
    private static func leer(_ defaults: UserDefaults) -> CifraGrande {
        defaults.string(forKey: Keys.elegida).flatMap(CifraGrande.init(rawValue:)) ?? .deFabrica
    }
}
