//
//  GotaVivaSobreElMas.swift
//  Yala
//
//  La Gota viva sentada sobre el «+» (opción 6C de la revisión profunda de la mascota, aprobada por Jürgen el
//  18-dic-2026; card YAL-620). Una sola pila: la Gota (48 pt, toque de 48) se apoya en el «+» y al tocarla abre Yala IA;
//  el «+» sigue abriendo su hoja. Es la única Gota que se mueve sin parar en la pantalla: respira, parpadea cada ~4 s y
//  da un saltito cada ~12 s, sin cambiar de tamaño ni tapar nada (`MascotaPose.vivaDelMas`). Con «Reducir
//  movimiento», quieta.
//
//  La monta `BotonMas` cuando una de sus opciones es la de Yala IA (`BotonMasOpcion.esYalaIA`) y la mascota está
//  encendida. Tocarla elige esa opción, así que hereda todo lo que hoy decide su sitio: si Yala IA no está en el «+»
//  (Ajustes lo quita, `chatFABVisible`), no hay opción y no hay Gota; con el candado de Pro, elegirla lleva a la mejora.
//
//  Solo en la app.
//

import SwiftUI

/// Las reglas de la Gota del «+», puras.
enum GotaVivaSobreElMasLogic {
    /// El lado de la Gota y de su zona de toque (6C).
    static let lado: CGFloat = 48
    /// Cada cuánto parpadea y cada cuánto da el saltito (el movimiento vive en `MascotaPose.vivaDelMas`, que se comparte
    /// con los widgets como el resto del dibujo).
    static let parpadeo = MascotaPose.parpadeoViva
    static let salto = MascotaPose.saltoViva
    /// Lo que dura el saltito dentro de su ciclo.
    static let duracionSalto = MascotaPose.duracionSaltoViva

    /// La opción de Yala IA que la Gota representa, o `nil` si no hay Gota: sin opción de Yala IA en el «+» o con la
    /// mascota apagada.
    static func opcion(en opciones: [BotonMasOpcion], muestraMascota: Bool) -> BotonMasOpcion? {
        guard muestraMascota else { return nil }
        return opciones.first(where: \.esYalaIA)
    }

    /// Cuánto sube la Gota sobre el «+» para quedar sentada: el pie del cuerpo (y 182 del lienzo de 200) sobre el borde
    /// de arriba del círculo visible, que queda `(ladoGesto - lado del círculo) / 2` por debajo del borde del hueco.
    static func subida(ladoGesto: CGFloat, ladoCirculo: CGFloat) -> CGFloat {
        let pie = lado * 182 / 200
        let bordeDelCirculo = (ladoGesto - ladoCirculo) / 2
        // 1 pt de apoyo: se sienta, no flota.
        return pie - bordeDelCirculo - 1
    }
}

/// La Gota viva. La pone `BotonMas` encima del «+».
struct GotaVivaSobreElMas: View {
    let opcion: BotonMasOpcion
    let tocar: () -> Void

    @Environment(\.yalaTheme) private var theme
    @State private var activa = false

    var body: some View {
        Button(action: tocar) {
            MascotaGota(estado: .reposo, lado: GotaVivaSobreElMasLogic.lado, paleta: MascotaPaleta(tema: theme),
                        animada: activa, creceConTexto: false, ritmo: .vivaDelMas)
                .overlay(alignment: .topTrailing) {
                    if opcion.conCandado {
                        BotonMasCandado(lado: 16)
                    }
                }
                .frame(width: GotaVivaSobreElMasLogic.lado, height: GotaVivaSobreElMasLogic.lado)
                .contentShape(Rectangle())
        }
        .buttonStyle(BouncyButtonStyle())
        // Solo se mueve con su página a la vista y la app activa (las seis páginas siguen montadas).
        .animaSoloVisible($activa)
        .accessibilityLabel(opcion.texto)
        .accessibilityValue(opcion.conCandado ? L10n.Accessibility.proFeature : "")
        .accessibilityIdentifier("\(opcion.id)_gota")
    }
}
