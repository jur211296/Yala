//
//  TemaEnLaCuenta.swift
//  Yala
//
//  El tema elegido en este iPhone, para que Yala web abra con el mismo (YAL-883). Va de ida: lo lee la web mientras en ese
//  navegador no se elija otro. Ni la web ni otro iPhone cambian con él el tema de este teléfono; por eso lleva su propia clave
//  y no la de `ThemeManager` («userTheme»).
//

import Foundation

enum TemaEnLaCuenta {
    /// El tema elegido antes de que viajara ya se subió, o no había ninguno elegido.
    nonisolated static let subidoKey = "temaDeLaApp.subido"

    /// Los nombres que entiende la web (`TEMA_DE_LA_APP` en `webapp/src/worker/lecturas/preferencias.ts`).
    static func texto(_ tema: AppTheme, variante: TranslucentVariant) -> String {
        switch tema {
        case .system: "system"
        case .light: "light"
        case .dark: "dark"
        case .indigo: "indigo"
        case .rosa: "rosa"
        case .teal: "teal"
        case .minimalist: "minimalist"
        case .liquidGlass: "liquidGlass"
        case .translucent:
            switch variante {
            case .indigo: "translucent.indigo"
            case .rosa: "translucent.rosa"
            case .teal: "translucent.teal"
            }
        }
    }

    /// Al elegir un tema. Sin sesión en la nube no sale nada y le toca a `uploadOnce`.
    static func publicar(_ tema: AppTheme, variante: TranslucentVariant) {
        let sync = PreferenceSyncService.shared
        sync.set(string: texto(tema, variante: variante), forKey: PrefSyncKey.temaDeLaApp.rawValue)
        UserDefaults.standard.set(sync.canPublish, forKey: subidoKey)
    }

    /// Llegó el que se eligió en otro teléfono: subir el de aquí, que es de antes, lo pisaría.
    static func noteArrived(defaults: UserDefaults) {
        defaults.set(true, forKey: subidoKey)
    }

    /// Una vez por teléfono, al arrancar: sube el tema que ya estaba elegido. Quien nunca eligió ninguno no sube nada, y su web
    /// sigue como estaba. Sin destino a mano no marca nada y lo intenta en el siguiente arranque. Molde: `CifraGrandeStore`.
    static func uploadOnce(defaults: UserDefaults = .standard, canPublish: Bool, publish: (String) -> Void) {
        guard !defaults.bool(forKey: subidoKey) else { return }
        if defaults.object(forKey: "userTheme") != nil, let tema = AppTheme(rawValue: defaults.integer(forKey: "userTheme")) {
            guard canPublish else { return }
            publish(texto(tema, variante: TranslucentVariant(rawValue: defaults.integer(forKey: "translucentVariant")) ?? .indigo))
        }
        defaults.set(true, forKey: subidoKey)
    }
}
