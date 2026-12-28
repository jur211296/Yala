//
//  GotaVivaSobreElMas.swift
//  Yala
//
//  La Gota viva que flota encima del «+», de pie sobre su propio suelo (build 7 de 2.4, card YAL-678; Jürgen,
//  21-dic-2026: «sentada sobre el (+) entorpece un poco el clic, quizá podría ser un poquito más grande y flotar sobre un
//  suelo encima del (+), claramente separados»). Hasta entonces se sentaba en su borde (opción 6C del 18-dic, YAL-620) y
//  su zona de toque pisaba la de arriba del «+».
//
//  Mide 56 pt, y su zona de toque termina 2 pt por encima del hueco del gesto del «+»: ningún toque ni pulsación larga
//  del «+» cae en ella. Tocarla abre Yala IA; el «+» sigue abriendo su hoja. Es la única Gota que se mueve sin parar en la
//  pantalla: respira, parpadea cada ~4 s y da un saltito cada ~12 s (`MascotaPose.vivaDelMas`). Con «Reducir movimiento»,
//  quieta. Lo que sube sobre el «+» lo descuenta el margen de abajo de cada página (`DS.Button.compactFabClearance`):
//  al final del scroll no tapa la última fila.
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
    /// El lado de la Gota y de su zona de toque: el «mediano», el de la Gota que habla.
    static let lado: CGFloat = MascotaLado.mediano
    /// El suelo sobre el que está de pie: una plataforma fina, dentro del mismo cuadro de la Gota.
    static let suelo = CGSize(width: 38, height: 9)
    /// Lo que queda entre la zona de toque de la Gota y el hueco del gesto del «+».
    static let separacion: CGFloat = DS.Spacing.xxs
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

    /// Cuánto sube la Gota desde el borde de arriba del hueco del gesto del «+»: su cuadro entero más la separación.
    static var subida: CGFloat { lado + separacion }

    /// El aire que se ve entre el suelo de la Gota y el círculo del «+», que es menor que el hueco de su gesto.
    static func aire(ladoGesto: CGFloat, ladoCirculo: CGFloat) -> CGFloat {
        separacion + (ladoGesto - ladoCirculo) / 2
    }

    /// Lo que la Gota añade por encima del círculo del «+»: el margen de más que necesita el final de cada página.
    static func alto(ladoGesto: CGFloat, ladoCirculo: CGFloat) -> CGFloat {
        lado + aire(ladoGesto: ladoGesto, ladoCirculo: ladoCirculo)
    }

    /// ¿Puede haber Gota encima del «+»? Lee la maestra de la mascota de donde la guarda `AppPreferences` (encendida de
    /// fábrica), porque el margen es un token y no tiene entorno. No mira `chatFABVisible`: en Compartido la Gota sale
    /// igual, y quedarse corto ahí taparía un monto.
    static func reservaSitio(defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: "mascotaVisible") == nil || defaults.bool(forKey: "mascotaVisible")
    }
}

/// La Gota viva sobre su suelo. La pone `BotonMas` encima del «+», dentro de `MascotaEscondible`.
struct GotaVivaSobreElMas: View {
    let opcion: BotonMasOpcion
    let tocar: () -> Void

    @Environment(\.yalaTheme) private var theme
    @State private var activa = false

    var body: some View {
        Button(action: tocar) {
            MascotaGota(estado: .reposo, lado: GotaVivaSobreElMasLogic.lado, paleta: MascotaPaleta(tema: theme),
                        animada: activa, creceConTexto: false, ritmo: .vivaDelMas)
                .background(alignment: .bottom) { suelo }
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

    private var suelo: some View {
        SuperficieDeLaGota(forma: Ellipse(), borde: 1)
            .shadow(color: .black.opacity(0.22), radius: 4, y: 2)
            .frame(width: GotaVivaSobreElMasLogic.suelo.width, height: GotaVivaSobreElMasLogic.suelo.height)
    }
}

/// La superficie limpia que acompaña a la Gota: su suelo encima del «+» (el círculo de Yala IA es translúcido, YAL-694).
/// El color de las tarjetas con el borde del acento, sin dorado. Es opaca porque flota sobre cualquier contenido y en los
/// temas oscuros la tarjeta es casi transparente; ahí, además, un punto más clara (el tono de `contentControlFill`).
struct SuperficieDeLaGota<Forma: InsettableShape>: View {
    let forma: Forma
    let borde: CGFloat

    @Environment(\.yalaTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        forma.fill(theme.background)
            .overlay(forma.fill(theme.card))
            .overlay(forma.fill(.white.opacity(colorScheme == .dark ? 0.12 : 0)))
            .overlay(forma.strokeBorder(theme.accentText.opacity(colorScheme == .dark ? 0.7 : 0.4), lineWidth: borde))
    }
}
