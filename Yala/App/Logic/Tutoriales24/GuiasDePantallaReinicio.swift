//
//  GuiasDePantallaReinicio.swift
//  Yala
//
//  «Volver a ver las guías», al final de «Aprende Yala»: las guías de cada pantalla vuelven a salir una vez. Borra las
//  mismas marcas de «visto» que pone a quien vuelve con datos (`ReturningUserBeginnerTips.seenKeys`: las guías de cada
//  pestaña y los tours) y la de «Tus gráficas viven en Más» (`LaterChartsGuideLogic`). No toca Primeros pasos, ni los
//  datos, ni el avance de ninguna guía por pasos: solo lo que dice «esta guía ya salió».
//

import Foundation

enum GuiasDePantallaReinicio {
    /// Las marcas que se borran.
    static var claves: [String] {
        ReturningUserBeginnerTips.seenKeys + [LaterChartsGuideLogic.shownKey]
    }

    static func volverAVer(defaults: UserDefaults = .standard) {
        for clave in claves { defaults.removeObject(forKey: clave) }
    }
}
