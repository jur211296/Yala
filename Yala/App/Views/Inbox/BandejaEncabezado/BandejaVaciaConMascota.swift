//
//  BandejaVaciaConMascota.swift
//  Yala
//
//  La Bandeja al día. Con la mascota (y «Vacíos, errores y carga» encendido) lo dice Yala IA: la Gota grande a la
//  izquierda y su globo con «Sin borradores pendientes» y qué llegará aquí, en primera persona (pieza 4 de la revisión de
//  la mascota, opción 7A, card YAL-623; antes, la Gota de 56 pt centrada de adorno, punto 8 de YAL-457). Con la mascota
//  apagada, el vacío de siempre (`YalaEmptyState` con su icono).
//
//  El vacío ocupa la pantalla de la Bandeja, así que la Gota va grande (96 pt, la que la regla admite en los vacíos a
//  pantalla completa). Con texto de accesibilidad vuelve al contexto de uso: 56 pt con su tope y, si no cabe, solo el
//  texto.
//

import SwiftUI

struct BandejaVaciaConMascota: View {
    let title: String
    let message: String

    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.dynamicTypeSize) private var tipoDeLetra

    /// El sitio de la mascota de este vacío: su interruptor es «Vacíos, errores y carga». El `body` lo escribe literal:
    /// una prueba de cableado lo busca así.
    static let sitio: MascotaSitio = .vaciosErroresCarga

    var body: some View {
        if appPreferences.muestraMascota(en: .vaciosErroresCarga) {
            let grande = !tipoDeLetra.isAccessibilitySize
            GotaQueHabla(
                sitio: .vaciosErroresCarga,
                dice: GotaDice(id: "bandeja-vacia", partes: [.destacado(title),
                                                             .texto("\n" + MascotaBandejaText.Pestanas.bandejaVacio)]),
                lado: grande ? MascotaLado.grande : MascotaLado.mediano)
            .mascotaContexto(grande ? .bienvenida : .uso)
            .padding(.horizontal, DS.Spacing.lg)
            .frame(maxWidth: .infinity)
            // La Gota no se lee (es decoración): el id va en el contenedor, para que las pruebas la encuentren.
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("inbox_empty_mascota")
        } else {
            YalaEmptyState(icon: "tray", title: title, message: message)
        }
    }
}
