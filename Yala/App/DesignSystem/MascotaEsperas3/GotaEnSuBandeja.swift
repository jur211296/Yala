//
//  GotaEnSuBandeja.swift
//  Yala
//
//  «Descansa en su bandeja» (maqueta A3): la Gota duerme en una bandeja mientras Yala busca el movimiento del banco cuya
//  notificación se tocó, despierta con un saltito cuando llega y se queda despierta si no llega (maqueta C5, card YAL-727).
//
//  Con «Reducir movimiento», o dentro de `.mascotaSinAnimar()`, quieta con la cara de su estado. Para VoiceOver es
//  decoración: lo que pasa lo dice el texto de al lado.
//

import SwiftUI

/// Cómo está la Gota de la bandeja.
enum GotaEnSuBandejaEstado: Equatable, Sendable {
    case dormida, llego, noLlega

    var cara: MascotaCara {
        switch self {
        case .dormida: .dormido
        case .llego: .feliz
        case .noLlega: .mira
        }
    }

    /// La pose `t` segundos después de entrar en el estado.
    func pose(segundo t: Double) -> MascotaPose {
        switch self {
        case .dormida:
            var p = MascotaPose()
            let r = MascotaPose.suave(MascotaPose.fraccion(t, Self.respiracion))
            p.cuerpoEscalaX = 1 + 0.025 * r
            p.cuerpoEscalaY = 1 - 0.035 * r
            return p
        case .llego:
            return MascotaPose.saludo(segundo: t)
        case .noLlega:
            return MascotaPose.vivaDelMas(segundo: t)
        }
    }

    /// Dormida respira más despacio que despierta (3,6 s).
    static let respiracion: Double = 4.8
}

/// Una de las dos «z»: sube, crece y se funde.
struct ZetaDeLaGota: Equatable {
    static let periodo: Double = 3.2
    /// Dónde se quedan con «Reducir movimiento».
    static let quieta: Double = 0.35 * periodo

    /// En el lienzo de 200 de la Gota.
    let centro: CGPoint
    let cuerpo: CGFloat
    let opacidad: Double

    init(_ i: Int, segundo t: Double) {
        let u = MascotaPose.fraccion(t / Self.periodo + Double(i) * 0.5, 1)
        centro = CGPoint(x: 148 + 22 * u + 4 * sin(6 * u), y: 62 - 44 * u)
        cuerpo = 14 + 10 * u
        opacidad = min(1, max(0, sin(u * .pi) * 1.2))
    }
}

struct GotaEnSuBandeja: View {
    /// El lienzo de la maqueta.
    static let escena = CGSize(width: 300, height: 232)
    /// Dentro de la tarjeta del aviso.
    static let escalaCompacta: CGFloat = 0.42

    let estado: GotaEnSuBandejaEstado
    var escala: CGFloat = 1

    @Environment(\.accessibilityReduceMotion) private var reducirMovimiento
    @Environment(\.mascotaAnimacionPermitida) private var animacionPermitida

    var body: some View {
        EscenaDeLaBandeja(
            estado: estado, escala: escala,
            anima: MascotaGota.anima(pedida: true, permitida: animacionPermitida, reducirMovimiento: reducirMovimiento))
            // Cada estado, su propio reloj: el saltito de «¡Llegó!» empieza al llegar.
            .id(estado)
            .frame(width: Self.escena.width * escala, height: Self.escena.height * escala)
            .accessibilityHidden(true)
    }
}

private struct EscenaDeLaBandeja: View {
    let estado: GotaEnSuBandejaEstado
    let escala: CGFloat
    let anima: Bool

    @Environment(\.yalaTheme) private var theme
    @Environment(\.colorScheme) private var esquema
    @State private var desde = Date()

    var body: some View {
        if anima {
            TimelineView(.animation(minimumInterval: MascotaGota.intervalo)) { linea in
                let t = max(0, linea.date.timeIntervalSince(desde))
                lienzo(pose: estado.pose(segundo: t), zetas: t)
            }
        } else {
            lienzo(pose: MascotaPose(), zetas: ZetaDeLaGota.quieta)
        }
    }

    private var oscuro: Bool { esquema == .dark }
    /// La bandeja: blanca en claro; en oscuro, un tono por encima del fondo con algo del color del tema.
    private var bandeja: Color {
        oscuro ? theme.background.mix(with: theme.accent, by: 0.14).mix(with: .white, by: 0.06) : .white
    }
    private var borde: Color {
        // A11Y-DM: el borde claro de la maqueta; en oscuro sale del tema.
        oscuro ? theme.background.mix(with: theme.accent, by: 0.26).mix(with: .white, by: 0.14) : Color(hex: "#D9D9E3")
    }

    private func lienzo(pose: MascotaPose, zetas t: Double) -> some View {
        Canvas { ctx, _ in
            ctx.scaleBy(x: escala, y: escala)

            var halo = ctx
            halo.translateBy(x: 150, y: 130)
            halo.scaleBy(x: 1, y: 2.0 / 3.0)
            halo.fill(
                Path(ellipseIn: CGRect(x: -150, y: -150, width: 300, height: 300)),
                with: .radialGradient(
                    Gradient(colors: [theme.accent.opacity(oscuro ? 0.26 : 0.16), theme.accent.opacity(0)]),
                    center: .zero, startRadius: 0, endRadius: 150))

            ctx.fill(Path(ellipseIn: CGRect(x: 32, y: 215, width: 236, height: 14)), with: .color(.black.opacity(0.22)))
            ctx.fill(Self.detras, with: .color(borde))

            var gota = ctx
            gota.translateBy(x: 67, y: 8)
            gota.scaleBy(x: 0.83, y: 0.83)
            MascotaDibujo.pintarPersonaje(&gota, cara: estado.cara, pose: pose, paleta: MascotaPaleta(tema: theme))

            ctx.fill(Self.delante, with: .color(bandeja))
            ctx.stroke(Self.delante, with: .color(borde), lineWidth: 1.5)

            if estado == .dormida {
                for i in 0..<2 {
                    let z = ZetaDeLaGota(i, segundo: t)
                    gota.draw(
                        Text(verbatim: "z")
                            .font(.system(size: z.cuerpo, weight: .bold, design: .rounded)) // A11Y-DT: parte del dibujo
                            .foregroundStyle(theme.accentText.opacity(z.opacidad)),
                        at: z.centro)
                }
            }
        }
    }

    /// `M62 142L238 142L262 184L38 184Z`
    private static let detras: Path = {
        var p = Path()
        p.addLines([CGPoint(x: 62, y: 142), CGPoint(x: 238, y: 142), CGPoint(x: 262, y: 184), CGPoint(x: 38, y: 184)])
        p.closeSubpath()
        return p
    }()

    /// El frente, con la muesca donde se apoya la Gota.
    private static let delante: Path = {
        var p = Path()
        func q(_ cx: CGFloat, _ cy: CGFloat, _ x: CGFloat, _ y: CGFloat) {
            p.addQuadCurve(to: CGPoint(x: x, y: y), control: CGPoint(x: cx, y: cy))
        }
        p.move(to: CGPoint(x: 46, y: 152))
        q(38, 152, 38, 162)
        p.addLine(to: CGPoint(x: 38, y: 202))
        q(38, 220, 56, 220)
        p.addLine(to: CGPoint(x: 244, y: 220))
        q(262, 220, 262, 202)
        p.addLine(to: CGPoint(x: 262, y: 162))
        q(262, 152, 254, 152)
        p.addLine(to: CGPoint(x: 204, y: 152))
        q(194, 152, 191, 161)
        q(187, 174, 174, 174)
        p.addLine(to: CGPoint(x: 126, y: 174))
        q(113, 174, 109, 161)
        q(106, 152, 96, 152)
        p.closeSubpath()
        return p
    }()
}

// MARK: - En la Bandeja

/// Qué enseña la Bandeja del movimiento del banco que se está buscando, y cuándo se calla la Gota que explica la pestaña.
enum GotaDelAvisoLogica {
    /// Cuánto se queda «¡Llegó!» antes de dejar la lista sola.
    static let duracionLlego: Double = 2.6

    static func estado(buscando: Bool, sinLlegar: Bool, llego: Bool) -> BuscandoAvisoBancoView.Estado? {
        if buscando { return .buscando }
        if sinLlegar { return .sinLlegar }
        return llego ? .llego : nil
    }

    /// El aviso se pinta encima de la lista o en lugar del vacío de «Pendientes» y «De la IA»; en los demás vacíos, no.
    static func seVe(hayAviso: Bool, listaVacia: Bool, vacioDePendientes: Bool, enSeleccion: Bool) -> Bool {
        guard hayAviso else { return false }
        return listaVacia ? vacioDePendientes : !enSeleccion
    }

    /// Nunca dos Gotas a la vez: la que explica la Bandeja se calla mientras se ve la del aviso o la del vacío.
    static func explicaLaBandeja(avisoConGotaALaVista: Bool, hablaElVacio: Bool) -> Bool {
        !avisoConGotaALaVista && !hablaElVacio
    }
}
