//
//  OfertaFinalEnPantallaBaja.swift
//  Yala
//
//  Robustez de avisos y correo (29-nov-2026), punto 5: en el iPhone SE la tarjeta «¡Listo por ahora!» del Panel dejaba
//  «Empezar mi mes gratis» debajo de la barra de pestañas (medido: el botón acababa en y=699 y la barra empieza en 584).
//  Con pantalla baja y texto normal, la oferta sube detrás del título de la tarjeta, antes de «Dejaste para después» y la
//  fila de los pasos: así el botón se ve sin bajar. No se quita nada; lo demás queda debajo, a un desplazamiento.
//
//  Con texto de accesibilidad no se reordena: ahí todo crece y bajar es lo esperado (lo dice la prueba de interfaz).
//

import CoreGraphics

nonisolated enum OfertaFinalEnPantallaBaja {

    /// Por debajo de este alto, la pantalla es baja. Es el alto del scroll del Panel CONTANDO lo que pasa bajo las barras:
    /// 667 en el SE, 678 en el Duo cerrado, 844 o más en los demás iPhone en vertical. Queda en medio, con margen.
    static let altoMaximo: CGFloat = 740

    /// ¿Va la oferta delante de lo que quedó para después? Solo con la oferta en la tarjeta, con pasos para después (sin
    /// ellos la tarjeta ya es corta), pantalla baja medida y texto normal.
    static func ofertaPrimero(
        conOferta: Bool, conPendientes: Bool, altoDelPanel: CGFloat, textoDeAccesibilidad: Bool
    ) -> Bool {
        conOferta && conPendientes && !textoDeAccesibilidad && altoDelPanel > 0 && altoDelPanel < altoMaximo
    }
}
