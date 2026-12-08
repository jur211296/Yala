//
//  IntegracionesIAVistas.swift
//  Yala
//
//  Las IA que este teléfono vio conectadas, POR CUENTA de Yala. Es la fuente de «Vuelve a conectar»: una IA que el
//  conector dejó de listar sin que la persona la desconectara desde Yala perdió el acceso (lo quitó la propia IA, o
//  caducó). Se apunta al ver la lista y se borra al desconectar desde Integraciones. Va atada a la cuenta para que,
//  tras entrar con otra, no salga «Vuelve a conectar» por lo que conectó la anterior. Es del dispositivo: no se
//  sincroniza.
//

import Foundation

enum IntegracionesIAVistas {
    static let keyPrefix = "integraciones24.iaVistas."

    static func key(cuenta: String) -> String { keyPrefix + cuenta }

    static func leer(cuenta: String?, defaults: UserDefaults = .standard) -> Set<ConectaTuIALogic.Provider> {
        guard let cuenta, !cuenta.isEmpty else { return [] }
        return Set((defaults.stringArray(forKey: key(cuenta: cuenta)) ?? []).compactMap(ConectaTuIALogic.Provider.init(rawValue:)))
    }

    /// Suma las que el conector lista ahora. Las que no lista se quedan: son las que piden «Vuelve a conectar».
    static func apuntar(_ conectadas: Set<ConectaTuIALogic.Provider>, cuenta: String?, defaults: UserDefaults = .standard) {
        guard let cuenta, !cuenta.isEmpty, !conectadas.isEmpty else { return }
        let todas = leer(cuenta: cuenta, defaults: defaults).union(conectadas)
        defaults.set(todas.map(\.rawValue).sorted(), forKey: key(cuenta: cuenta))
    }

    /// La persona la desconectó desde Yala: deja de pedir «Vuelve a conectar».
    static func olvidar(_ ia: ConectaTuIALogic.Provider, cuenta: String?, defaults: UserDefaults = .standard) {
        guard let cuenta, !cuenta.isEmpty else { return }
        let resto = leer(cuenta: cuenta, defaults: defaults).subtracting([ia])
        defaults.set(resto.map(\.rawValue).sorted(), forKey: key(cuenta: cuenta))
    }

    /// El proveedor de una conexión del conector, por su nombre («Claude», «ChatGPT», «Grok»).
    static func proveedor(de conexion: AIConnection) -> ConectaTuIALogic.Provider? {
        ConectaTuIALogic.Provider(name: conexion.ia)
    }
}
