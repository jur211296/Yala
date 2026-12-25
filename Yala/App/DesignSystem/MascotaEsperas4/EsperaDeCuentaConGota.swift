//
//  EsperaDeCuentaConGota.swift
//  Yala
//
//  Una sola pieza para las esperas de entrar a tu cuenta (maqueta D3, card YAL-728): revisar iCloud, comprobar, verificar,
//  crear, conectar y activar. La Gota trabaja donde estaba la ruedita; el logo, el texto y el porcentaje son los de siempre.
//
//  Quien la monta mira antes `appPreferences.muestraMascota(en: .bienvenida)`: con la mascota apagada, su espera de hoy.
//  Las esperas que borran datos o cierran una sesión no la usan (decisión de Jürgen del 22-dic-2026).
//

import SwiftUI

/// Qué se está esperando: de ahí sale el gesto.
enum EsperaDeCuenta: Equatable {
    case revisarICloud
    case comprobar
    case verificar
    case crear
    /// Con la fracción de la barra: al llenarse, la Gota celebra.
    case conectar(Double)
    case activar

    var estado: MascotaEstado {
        switch self {
        case .revisarICloud: .ayuda
        case .comprobar, .verificar: .pensando
        case .crear, .activar: .propone
        case .conectar(let fraccion): fraccion >= 1 ? .loHizo : .sincronizando
        }
    }

    var repite: Bool { estado != .loHizo }
}

extension View {
    /// Acerca la Gota al logo, como en las maquetas: la pantalla reparte su alto en partes iguales, y el aire de abajo la
    /// sube. Con texto de accesibilidad ese sitio es para el texto.
    func cercaDelLogo(aire: CGFloat = CercaDelLogo.aire) -> some View { modifier(CercaDelLogo(debajo: aire)) }
}

struct CercaDelLogo: ViewModifier {
    static let aire: CGFloat = 120
    /// Con la barra y el porcentaje debajo del texto, que ya ocupan parte.
    static let aireConBarra: CGFloat = 60

    let debajo: CGFloat
    @Environment(\.dynamicTypeSize) private var tipoDeLetra

    func body(content: Content) -> some View {
        content.padding(.bottom, tipoDeLetra.isAccessibilitySize ? 0 : debajo)
    }
}

struct EsperaDeCuentaConGota: View {
    let espera: EsperaDeCuenta
    let texto: String
    /// En la bienvenida el fondo es siempre oscuro; «Activando tu cuenta…» sigue el tema.
    var enLaBienvenida: Bool = true

    var body: some View {
        VStack(spacing: DS.Spacing.md) {
            GotaDeEspera(estado: espera.estado, lado: GotaDeEsperaLado.cuenta, sigue: espera.repite, luz: .cuenta,
                         enLaBienvenida: enLaBienvenida)
                .mascotaContexto(.bienvenida)
            Text(texto)
                .font(DS.Typography.title3)
                .foregroundStyle(enLaBienvenida ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, DS.Spacing.xl)
                .accessibilityAddTraits(.updatesFrequently)
        }
    }
}
