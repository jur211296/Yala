//
//  BandejaVaciaConMascota.swift
//  Yala
//
//  La Bandeja al día. Con la mascota (y «Vacíos, errores y carga» encendido), «Todo cae en la alcancía»: la Gota centrada y
//  las seis cosas que Yala apunta sola cayendo por su ranura una vez al abrir, con «Sin borradores pendientes» y qué llega
//  aquí debajo (maqueta A1 del 22-dic-2026, card YAL-725; antes, la Gota de 96 pt con su globo, pieza 4 de YAL-623). Con la
//  mascota apagada, el vacío de siempre (`YalaEmptyState` con su icono).
//
//  Con texto de accesibilidad, o si la escena no cabe, el sitio es para el texto: la Gota que habla, en contexto de uso
//  (56 pt con su tope y, si no cabe, solo el texto).
//

import SwiftUI

struct BandejaVaciaConMascota: View {
    let title: String
    let message: String
    /// Si las fichas ya cayeron en esta visita. Lo guarda la Bandeja: cambiar de chip recrea este vacío.
    @Binding var yaCayeron: Bool

    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.dynamicTypeSize) private var tipoDeLetra

    /// El sitio de la mascota de este vacío: su interruptor es «Vacíos, errores y carga». El `body` lo escribe literal:
    /// una prueba de cableado lo busca así.
    static let sitio: MascotaSitio = .vaciosErroresCarga

    /// El tamaño de la escena cuando la pantalla es baja (iPhone SE).
    private static let escalaBaja: CGFloat = 0.65

    var body: some View {
        if appPreferences.muestraMascota(en: .vaciosErroresCarga) {
            Group {
                if tipoDeLetra.isAccessibilitySize {
                    gotaQueHabla
                } else {
                    ViewThatFits(in: .vertical) {
                        alcancia(escala: 1)
                        alcancia(escala: Self.escalaBaja)
                        // Un iPhone SE con la letra más grande del ajuste normal: ni la escena baja cabe, y el sitio es
                        // para el mensaje (card YAL-732).
                        gotaQueHabla.desplazaSiNoCabe()
                    }
                    .mascotaContexto(.bienvenida)
                }
            }
            .frame(maxWidth: .infinity)
            // La Gota no se lee (es decoración): el id va en el contenedor, para que las pruebas la encuentren.
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("inbox_empty_mascota")
        } else {
            YalaEmptyState(icon: "tray", title: title, message: message)
                .desplazaSiNoCabe()
        }
    }

    private var gotaQueHabla: some View {
        GotaQueHabla(
            sitio: .vaciosErroresCarga,
            dice: GotaDice(id: "bandeja-vacia", partes: [.destacado(title), .texto("\n" + MascotaEsperas1Texto.bandejaVacia)]),
            lado: MascotaLado.mediano)
        .mascotaContexto(.uso)
        .padding(.horizontal, DS.Spacing.lg)
    }

    private func alcancia(escala: CGFloat) -> some View {
        VStack(spacing: DS.Spacing.lg) {
            BandejaAlcancia(yaCayeron: $yaCayeron, escala: escala)
            VStack(spacing: DS.Spacing.sm) {
                Text(title)
                    .font(DS.Typography.title3)
                    .foregroundStyle(.thPrimaryText)
                    .accessibilityAddTraits(.isHeader)
                Text(MascotaEsperas1Texto.bandejaVacia)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.thSecondaryText)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, DS.Spacing.xxxl)
        }
    }
}

private extension View {
    /// Como siempre si cabe; si no, se desplaza en vez de cortar el mensaje (card YAL-732). Con texto de accesibilidad la
    /// Bandeja entera ya se desplaza, y ahí siempre cabe.
    func desplazaSiNoCabe() -> some View {
        ViewThatFits(in: .vertical) {
            self
            ScrollView { self }
                .scrollIndicatorsFlash(onAppear: true)
        }
    }
}
