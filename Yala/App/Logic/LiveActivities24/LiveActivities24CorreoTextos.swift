//
//  LiveActivities24CorreoTextos.swift
//  Yala
//
//  Los textos de la tarjeta de un gasto del correo del banco (2.4, card YAL-561). Esa tarjeta la abre el servidor con Yala
//  cerrada, así que los textos le llegan traducidos: la app los manda con su token (`plantilla`) en el idioma de Yala, y
//  los vuelve a mandar si la persona lo cambia. Los huecos `{monto}` y `{comercio}` los llena el servidor.
//
//  Casi todos son los de la tarjeta de Apple Pay; propios, solo la cabecera, «Elige en Yala» y lo que lee VoiceOver.
//

import Foundation

enum LiveActivities24CorreoTextos {
    /// Los once textos del contrato con el gateway (`gateway/src/mail/liveactivityCorreo/contrato.ts`).
    static func plantilla(resolution: LocaleResolution = LanguageManager.resolved) -> [String: String] {
        func t(_ clave: String) -> String { LiveActivities24Texto.string(clave, resolution: resolution) }
        return [
            "cabecera": t("cabecera.correo"),
            "titulo": t("applePay.titulo"),
            "guardar": t("boton.guardar"),
            "guardarAccesible": t("a11y.guardarApplePay"),
            "editar": t("boton.editar"),
            "editarAccesible": t("a11y.editarApplePay"),
            "aprobarEnYala": t("boton.completar"),
            "elegirEnYala": t("correo.elegirEnYala"),
            "resumenAccesible": t("correo.resumen"),
            // El aviso que suena al abrirse la tarjeta es el mismo de siempre.
            "avisoTitulo": general("notifications.bankMail.title", resolution),
            "avisoCuerpo": general("notifications.bankMail.expense", resolution)
                .replacingOccurrences(of: "%1$@", with: "{monto}")
                .replacingOccurrences(of: "%2$@", with: "{comercio}"),
        ]
    }

    static var cabecera: String { LiveActivities24Texto.string("cabecera.correo") }

    private static func general(_ clave: String, _ resolution: LocaleResolution) -> String {
        let vacio = "__YALA_MISSING__"
        let propio = resolution.bundle.localizedString(forKey: clave, value: vacio, table: nil)
        guard propio == vacio else { return propio }
        return (resolution.parentBundle ?? .main).localizedString(forKey: clave, value: clave, table: nil)
    }
}
