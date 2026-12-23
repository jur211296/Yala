//
//  GotaConGlobo.swift
//  Yala
//
//  La Gota de 56 pt con un globo que envuelve lo que la pantalla ya pintaba (build 7 · lote 3, card YAL-679). Es la
//  forma de `GotaQueHabla` para lo que no es una frase: el resumen con IA de Tendencias y Distribución, con sus viñetas y
//  su «Regenerar». Mismas reglas: saluda una vez al aparecer, y si la mascota está apagada o el texto de accesibilidad no
//  le deja sitio, se pinta `sinGota`, lo de siempre.
//
//  El globo mide de alto como poco lo que la Gota: así una frase de una línea también lleva su cola.
//

import SwiftUI

struct GotaConGlobo<Contenido: View, SinGota: View>: View {
    let sitio: MascotaSitio
    var estado: MascotaEstado = .reposo
    @ViewBuilder let contenido: () -> Contenido
    @ViewBuilder let sinGota: () -> SinGota

    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.dynamicTypeSize) private var tipoDeLetra
    @Environment(\.mascotaContexto) private var contexto
    @Environment(\.yalaTheme) private var theme
    @State private var saludoDesde = Date()
    @State private var saludando = false

    var body: some View {
        switch GotaQueHablaLogic.forma(muestraMascota: appPreferences.muestraMascota(en: sitio), contexto: contexto,
                                       tipoDeLetra: tipoDeLetra) {
        case .conGota(let lado):
            HStack(alignment: .top, spacing: DS.Spacing.xs) {
                MascotaGota(estado: estado, lado: lado, paleta: MascotaPaleta(tema: theme), animada: saludando,
                            creceConTexto: false, ritmo: .saludo(desde: saludoDesde))
                contenido()
                    .padding(DS.Spacing.md)
                    .frame(maxWidth: .infinity, minHeight: lado, alignment: .leading)
                    .padding(.leading, GloboConCola.colaAncho)
                    .background(.thCard, in: GloboConCola(colaCentroY: lado / 2))
                    .overlay(GloboConCola(colaCentroY: lado / 2).stroke(theme.cardBorder, lineWidth: 1))
            }
            .onAppear {
                saludoDesde = Date()
                saludando = true
            }
            .task(id: saludando) {
                guard saludando else { return }
                do {
                    try await Task.sleep(for: .seconds(GotaQueHablaLogic.duracionSaludo))
                } catch {
                    return
                }
                saludando = false
            }
        case .tarjeta:
            sinGota()
        }
    }
}

/// La Gota con una sola frase. Para VoiceOver, «Yala IA: …», como `GotaQueHabla`.
struct GotaConFrase<SinGota: View>: View {
    let sitio: MascotaSitio
    var estado: MascotaEstado = .reposo
    let frase: String
    var destacada: Bool = false
    let identificador: String
    @ViewBuilder let sinGota: () -> SinGota

    var body: some View {
        GotaConGlobo(sitio: sitio, estado: estado) {
            Text(frase)
                .font(destacada ? DS.Typography.subheadlineEmphasized : DS.Typography.subheadline)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(MascotaText.dice(quien: MascotaText.nombre, texto: frase))
                .accessibilityIdentifier(identificador)
        } sinGota: {
            sinGota()
        }
    }
}

/// «Yala IA» encima de lo que escribió la IA, con la letra de los globos de `GotaQueHabla`.
struct GotaFirma: View {
    let identificador: String

    var body: some View {
        Text(MascotaText.nombre)
            .font(DS.Typography.labelSmall.weight(.semibold))
            .foregroundStyle(.thAccentText)
            .accessibilityIdentifier(identificador)
    }
}
