//
//  EnlaceUniversalProLogic.swift
//  Yala
//
//  YAL-638 · Los candados de Yala web llevan a Yala Pro en el iPhone. El QR (computadora) y el botón (celular) abren
//  `https://yala-app.pe/pro`, que el AASA del sitio declara como enlace universal; la página web `/pro`, sin la app o
//  en la misma web, ofrece «Abrir en Yala» con el esquema propio (`yala://pro`, `yaladev://pro` en dev). Los dos
//  caminos llegan aquí y abren la misma página de Pro que el banner del Panel.
//
//  Lógica pura: qué enlace es de Pro y qué pide al router. Las invitaciones (`/invite`) no pasan por aquí: quien llama
//  las mira antes, como siempre.
//

import Foundation

enum EnlaceUniversalProLogic {

    /// La ruta del enlace universal de Pro en el sitio. La misma que declara el AASA.
    static let ruta = "/pro"

    /// El host del esquema propio: `yala://pro`.
    static let hostEsquema = "pro"

    /// Los dominios del sitio: los mismos que aceptan las invitaciones (`InviteLinkService.alternateHosts`).
    static var dominios: [String] { InviteLinkService.alternateHosts }

    /// ¿Este enlace abre la página de Pro? `https://yala-app.pe/pro` (con o sin barra final, con o sin query) o
    /// `<esquema>://pro`. Cualquier otro, no.
    static func esEnlacePro(_ url: URL, esquemaApp: String) -> Bool {
        guard let partes = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let esquema = partes.scheme?.lowercased() else { return false }
        let host = partes.host?.lowercased() ?? ""
        if esquema == "https" {
            let ruta = partes.path.hasSuffix("/") && partes.path.count > 1 ? String(partes.path.dropLast()) : partes.path
            return dominios.contains(host) && ruta.lowercased() == Self.ruta
        }
        if esquema == esquemaApp.lowercased() {
            let ruta = partes.path
            return host == hostEsquema && (ruta.isEmpty || ruta == "/")
        }
        return false
    }

    /// Lo que se pide al router para abrir la página de Pro. Va al Panel y abre ahí la hoja, como el banner. En la
    /// sesión de solo grupos no hay Panel donde montarla: se ofrece activar Yala completo, como cualquier enlace que
    /// necesita el Panel (`AppBootstrapper.executeAction`).
    static func intents(sesionSoloGrupos: Bool) -> [RouterIntent] {
        if sesionSoloGrupos { return [.presentFullModeActivation] }
        return [.navigate(.panel), .presentUpgradeSheet(.proPage)]
    }
}
