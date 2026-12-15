//
//  MascotaGota.swift
//  Yala
//
//  La vista de la mascota «Yala IA». Es lo que usan las otras diez piezas de la construcción:
//
//      MascotaGota(estado: .pensando, lado: MascotaLado.chico, paleta: MascotaPaleta(tema: theme), animada: true)
//
//  - `estado`: qué hace (`MascotaEstado`).
//  - `lado`: el lado del cuadro en puntos (`MascotaLado.chico/mediano/grande` o uno propio). En una pantalla de uso se
//    topa en 64 pt y con texto grande puede esconderse (`MascotaReglas.ladoVisible`): reserva el sitio con la vista,
//    no con un marco fijo, para que el texto se quede con el espacio cuando se esconde.
//  - `paleta`: los colores. En la app, `MascotaPaleta(tema: theme)`; en widgets, `MascotaPaleta(cuerpo:)`.
//  - `animada`: si se mueve. Por defecto quieta. Con «Reducir movimiento», o dentro de `.mascotaSinAnimar()`, se pinta
//    quieta con la cara del gesto aunque se pida animada.
//  - `sombra` y `encuadre`: la sombra del suelo y si se enseña el lienzo entero o solo el cuerpo (para 16–24 pt).
//
//  Para VoiceOver es decoración (oculta): lo que diga la mascota lo lee el texto que la acompaña. Antes de pintarla,
//  la pieza pregunta `appPreferences.muestraMascota(en:)`.
//
//  COMPARTIBLE CON YalaWidgets: solo SwiftUI. En un widget se pinta quieta (los widgets no animan).
//

import SwiftUI

struct MascotaGota: View {
    let estado: MascotaEstado
    var lado: CGFloat = MascotaLado.chico
    var paleta: MascotaPaleta = .maqueta
    var animada: Bool = false
    var sombra: Bool = true
    var encuadre: MascotaEncuadre = .completo
    /// `false` en un sitio de tamaño fijo que no crece con el texto (el círculo del (i)).
    var creceConTexto: Bool = true

    @Environment(\.accessibilityReduceMotion) private var reducirMovimiento
    @Environment(\.dynamicTypeSize) private var tipoDeLetra
    @Environment(\.mascotaContexto) private var contexto
    @Environment(\.mascotaAnimacionPermitida) private var animacionPermitida

    var body: some View {
        if let visible = MascotaReglas.ladoVisible(base: lado, contexto: contexto, tipoDeLetra: tipoDeLetra, creceConTexto: creceConTexto) {
            Group {
                if MascotaGota.anima(pedida: animada, permitida: animacionPermitida, reducirMovimiento: reducirMovimiento) {
                    TimelineView(.animation(minimumInterval: MascotaGota.intervalo)) { linea in
                        lienzo(lado: visible, pose: MascotaPose.en(estado, segundo: linea.date.timeIntervalSinceReferenceDate))
                    }
                } else {
                    lienzo(lado: visible, pose: .quieta(estado))
                }
            }
            .frame(width: visible, height: visible)
            .accessibilityHidden(true)
        }
    }

    private func lienzo(lado: CGFloat, pose: MascotaPose) -> some View {
        Canvas { ctx, _ in
            MascotaDibujo.pintar(&ctx, lado: lado, estado: estado, pose: pose, paleta: paleta, sombra: sombra, encuadre: encuadre)
        }
    }

    /// Cada cuánto se repinta una mascota que se mueve: 30 por segundo. Sus gestos son lentos (ciclos de 1–4,8 s) y a
    /// 60 se pagaba el doble sin verse distinto (medida en el ticket de la pieza 1).
    static let intervalo: TimeInterval = {
        #if DEBUG
        // Solo para medir en el arnés: `-mascota-60fps` repinta a 60.
        if ProcessInfo.processInfo.arguments.contains("-mascota-60fps") { return 1.0 / 60.0 }
        #endif
        return 1.0 / 30.0
    }()

    /// ¿Se mueve? Solo si se pidió, el contenedor lo permite y la persona no pidió «Reducir movimiento».
    static func anima(pedida: Bool, permitida: Bool, reducirMovimiento: Bool) -> Bool {
        pedida && permitida && !reducirMovimiento
    }
}

extension EnvironmentValues {
    /// `false` dentro de `.mascotaSinAnimar()`: las mascotas de dentro se pintan quietas.
    @Entry var mascotaAnimacionPermitida: Bool = true
}

extension View {
    /// Las mascotas de dentro no se mueven aunque se pidan animadas. Para listas que se desplazan y para cualquier
    /// pantalla que ya tenga otra mascota animada (`MascotaReglas.animadasALaVez`).
    func mascotaSinAnimar() -> some View {
        environment(\.mascotaAnimacionPermitida, false)
    }
}

#if DEBUG
#Preview("Estados") {
    ScrollView {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 80))]) {
            ForEach(MascotaEstado.allCases, id: \.self) { estado in
                VStack {
                    MascotaGota(estado: estado, lado: 64, animada: true)
                    Text(estado.rawValue).font(.caption2)
                }
            }
        }
        .padding()
    }
}
#endif
