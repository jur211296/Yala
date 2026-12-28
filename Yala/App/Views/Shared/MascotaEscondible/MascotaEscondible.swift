//
//  MascotaEscondible.swift
//  Yala
//
//  La Gota viva del «+» que se puede esconder (card YAL-771): empujada hacia la derecha queda recogida en el borde, a la
//  misma altura, asomando como una pestaña. Tocar la pestaña o arrastrarla hacia la izquierda la devuelve a su sitio;
//  ese toque no abre Yala IA. Se recuerda en el teléfono y vale en todas las pantallas (`@AppStorage` y no
//  `AppPreferences`: lo pidió así el encargo, y las páginas montadas se enteran a la vez).
//
//  La monta `BotonMas` en el hueco de encima del «+». El arrastre va con prioridad sobre el botón de la Gota: en cuanto
//  el dedo se mueve, el toque se cancela y no abre nada. No toca el gesto del «+», que es otra vista.
//

import SwiftUI

struct MascotaEscondible: View {
    let opcion: BotonMasOpcion
    /// Del borde derecho del hueco del «+» al borde de la página.
    let margen: CGFloat
    /// El borde de la página no es el de la pantalla (iPhone girado, barra vertical del Duo): la pestaña cierra sus
    /// cuatro esquinas, porque a su derecha se ve el fondo.
    let bordeLibre: Bool
    let abrirYalaIA: () -> Void

    @AppStorage(MascotaEscondibleLogic.clave) private var escondida = false
    @GestureState private var arrastre: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var muelle: Animation { .spring(response: 0.36, dampingFraction: 0.74) }

    var body: some View {
        ZStack {
            if escondida {
                MascotaPestana(id: "\(opcion.id)_pestana", bordeLibre: bordeLibre) { poner(false) }
                    .offset(x: arrastre)
                    .transition(.offset(x: MascotaEscondibleLogic.toque.width).combined(with: .opacity))
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .offset(x: margen)
            } else {
                GotaVivaSobreElMas(opcion: opcion, tocar: abrirYalaIA)
                    .accessibilityAction(named: Text(MascotaEscondibleText.esconder)) { poner(true) }
                    .offset(x: arrastre)
                    .transition(.offset(x: MascotaEscondibleLogic.recorrido).combined(with: .opacity))
            }
        }
        .frame(width: BotonMas.ladoGesto, height: GotaVivaSobreElMasLogic.lado)
        .highPriorityGesture(arrastrar)
        .dsAnimation(muelle, value: escondida, reduceMotion: reduceMotion)
        // Con el dedo puesto lo sigue sin retraso; al soltar a medias, vuelve con el muelle.
        .animation(reduceMotion || arrastre != 0 ? nil : muelle, value: arrastre)
    }

    private var arrastrar: some Gesture {
        DragGesture(minimumDistance: MascotaEscondibleLogic.distanciaMinima, coordinateSpace: .global)
            .updating($arrastre) { valor, estado, _ in
                estado = MascotaEscondibleLogic.desplazamiento(escondida: escondida, traslacion: valor.translation.width)
            }
            .onEnded { valor in
                guard MascotaEscondibleLogic.cambia(escondida: escondida, traslacion: valor.translation,
                                                    prevista: valor.predictedEndTranslation) else { return }
                poner(!escondida)
            }
    }

    private func poner(_ valor: Bool) {
        DS.Haptic.selection()
        escondida = valor
    }
}

/// La Gota asomada: media cara dentro de una pestaña pegada al borde.
private struct MascotaPestana: View {
    let id: String
    let bordeLibre: Bool
    let mostrar: () -> Void

    @Environment(\.yalaTheme) private var theme

    var body: some View {
        Button(action: mostrar) {
            // Quieta: escondida no pide atención.
            MascotaGota(estado: .reposo, lado: MascotaEscondibleLogic.ladoGota, paleta: MascotaPaleta(tema: theme),
                        sombra: false, creceConTexto: false)
                .frame(width: MascotaEscondibleLogic.pestana.width, height: MascotaEscondibleLogic.pestana.height,
                       alignment: .leading)
                .background { superficie }
                .clipShape(forma)
                .shadow(color: .black.opacity(0.18), radius: 4, y: 2)
                .frame(width: MascotaEscondibleLogic.toque.width, height: MascotaEscondibleLogic.toque.height,
                       alignment: .trailing)
                .contentShape(Rectangle())
        }
        .buttonStyle(BouncyButtonStyle())
        .accessibilityLabel(MascotaEscondibleText.mostrar)
        .accessibilityIdentifier(id)
    }

    private var forma: UnevenRoundedRectangle {
        let derecha = bordeLibre ? DS.Radius.lg : 0
        return UnevenRoundedRectangle(topLeadingRadius: DS.Radius.lg, bottomLeadingRadius: DS.Radius.lg,
                                      bottomTrailingRadius: derecha, topTrailingRadius: derecha, style: .continuous)
    }

    private var superficie: some View {
        SuperficieDeLaGota(forma: forma, borde: 1)
            // Pegada al borde de la pantalla, su línea derecha queda fuera.
            .padding(.trailing, bordeLibre ? 0 : -2)
    }
}

/// Los textos, solo para VoiceOver. Tabla propia (`MascotaEscondible.strings`), leída con el idioma de la app como
/// `MascotaText`.
enum MascotaEscondibleText {
    static let table = "MascotaEscondible"

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        let fullKey = "mascotaEscondible.\(key)"
        var value = resolution.bundle.localizedString(forKey: fullKey, value: sentinel, table: table)
        if value == sentinel, let parent = resolution.parentBundle {
            value = parent.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        if value == sentinel {
            value = Bundle.main.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        return value == sentinel ? fullKey : value
    }

    static var esconder: String { string("esconder") }
    static var mostrar: String { string("mostrar") }
}
