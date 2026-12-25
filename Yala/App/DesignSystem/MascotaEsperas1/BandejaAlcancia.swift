//
//  BandejaAlcancia.swift
//  Yala
//
//  «Todo cae en la alcancía», la Bandeja vacía (maqueta A1, card YAL-725): la Gota centrada y, en arco sobre ella, las seis
//  cosas que Yala apunta sola. Al abrir la Bandeja cada ficha cae por la ranura y vuelve a su sitio, y la Gota da un saltito
//  al final. Pasa una vez; después, todo quieto. Con «Reducir movimiento», quieto desde el principio.
//
//  Es decoración para VoiceOver: lo que dice está en el texto de debajo.
//

import SwiftUI

/// De dónde viene lo que llega a la Bandeja, en el orden del arco.
enum FichaDeLaBandeja: Int, CaseIterable, Identifiable, Sendable {
    case voz, fotos, correo, applePay, siri, pagosPlanificados

    var id: Int { rawValue }

    var simbolo: String {
        switch self {
        case .voz: "mic"
        case .fotos: "camera"
        case .correo: "envelope"
        case .applePay: "apple.logo"
        case .siri: "waveform"
        case .pagosPlanificados: "calendar"
        }
    }

    /// Los tonos de la maqueta: todos dejan leer el símbolo blanco en claro y en oscuro.
    var color: Color {
        switch self {
        case .voz: Color(hex: "#6063F1")
        case .fotos: Color(hex: "#0E7490")
        case .correo: Color(hex: "#C2410C")
        case .applePay: Color(hex: "#3A3A44")
        case .siri: Color(hex: "#6D28D9")
        case .pagosPlanificados: Color(hex: "#D6006B")
        }
    }

    /// La esquina de arriba a la izquierda en la escena.
    var sitio: CGPoint {
        switch self {
        case .voz: CGPoint(x: 14, y: 112)
        case .fotos: CGPoint(x: 43, y: 53)
        case .correo: CGPoint(x: 99, y: 18)
        case .applePay: CGPoint(x: 165, y: 18)
        case .siri: CGPoint(x: 221, y: 53)
        case .pagosPlanificados: CGPoint(x: 250, y: 112)
        }
    }
}

/// La caída, como función pura del tiempo desde que se abre la Bandeja (los `@keyframes` y el ritmo «recibe» de la maqueta).
enum CaidaEnLaAlcancia {
    static let escena = CGSize(width: 312, height: 258)
    static let ladoFicha: CGFloat = 48
    static let ladoGota: CGFloat = GotaDeEsperaLado.enorme
    static let sitioGota = CGPoint(x: 76, y: 92)
    /// La ranura de la Gota, en la escena.
    static let ranura = CGPoint(x: 156, y: 157)

    static let primera: Double = 0.5
    static let entreFichas: Double = 0.55
    /// Lo que dura todo: la Gota acaba respirando en su sitio, así que parar no se nota.
    static let duracion: Double = 7.2

    /// Dónde está una ficha respecto a su sitio.
    struct Ficha: Equatable, Sendable {
        var x: CGFloat = 0
        var y: CGFloat = 0
        var escala: CGFloat = 1
        var opacidad: Double = 1
    }

    private static let curva = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.5, y: 0),
                                                endControlPoint: UnitPoint(x: 0.6, y: 1))

    static func ficha(_ ficha: FichaDeLaBandeja, segundo t: Double) -> Ficha {
        let u = t - primera - Double(ficha.rawValue) * entreFichas
        guard u > 0, u < 1.04 else { return Ficha() }
        let haciaX = ranura.x - (ficha.sitio.x + ladoFicha / 2)
        let haciaY = ranura.y - (ficha.sitio.y + ladoFicha / 2)
        func tramo(_ desde: Double, _ hasta: Double) -> CGFloat { CGFloat(curva.value(at: (u - desde) / (hasta - desde))) }
        if u < 0.4 {
            let p = tramo(0, 0.4)
            return Ficha(x: haciaX * p, y: haciaY * p, escala: 1 - 0.78 * p)
        }
        if u < 0.448 {
            let p = tramo(0.4, 0.448)
            return Ficha(x: haciaX, y: haciaY + 14 * p, escala: 0.22 - 0.06 * p, opacidad: Double(1 - p))
        }
        // De vuelta en su sitio: aparece sin recorrer el camino.
        if u < 0.56 { return Ficha(escala: 0.6, opacidad: 0) }
        if u < 0.88 {
            let p = tramo(0.56, 0.88)
            return Ficha(escala: 0.6 + 0.46 * p, opacidad: Double(p))
        }
        return Ficha(escala: 1.06 - 0.06 * tramo(0.88, 1.04))
    }

    /// La Gota: respira, se hunde un poco con cada ficha, da un saltito al final y está contenta mientras cae todo. Va con
    /// el estado `loHizo` (la cara feliz) y sin sus chispas.
    static func gota(segundo t: Double) -> MascotaPose {
        var p = MascotaPose()
        p.objetoOpacidad = 0
        p.caraPrincipal = 0
        guard t > 0, t < duracion else { return p }
        let respira = MascotaPose.suave(MascotaPose.fraccion(t, 3.6))
        p.cuerpoEscalaX = 1 + 0.025 * respira
        p.cuerpoEscalaY = 1 - 0.035 * respira
        p.ojosEscalaY = MascotaPose.interpola(MascotaPose.fraccion(t, 4.4), [(0, 1), (0.93, 1), (0.96, 0.1), (1, 1)])
        p.caraPrincipal = MascotaPose.interpola(t / duracion, [(0, 0), (0.8 / duracion, 0), (0.95 / duracion, 1),
                                                               (6.2 / duracion, 1), (6.4 / duracion, 0), (1, 0)])
        for i in 0..<FichaDeLaBandeja.allCases.count {
            let u = (t - (0.82 + Double(i) * entreFichas)) / 0.42
            if u >= 0, u < 1 {
                let golpe = CGFloat(sin(u * .pi))
                p.escalaX = 1 + 0.05 * golpe
                p.escalaY = 1 - 0.06 * golpe
            }
        }
        let final = (t - 4.35) / 1.4
        if final >= 0, final < 1 { MascotaPose.saltito(&p, final, altura: 20) }
        return p
    }

    /// ¿Pasa la animación? Una vez por visita a la Bandeja, y nunca con «Reducir movimiento».
    static func pasa(yaPaso: Bool, permitida: Bool, reducirMovimiento: Bool) -> Bool {
        MascotaGota.anima(pedida: !yaPaso, permitida: permitida, reducirMovimiento: reducirMovimiento)
    }
}

struct BandejaAlcancia: View {
    /// Si ya cayeron en esta visita: cambiar de chip y volver no las hace caer otra vez.
    @Binding var yaCayeron: Bool
    /// Menos de 1 cuando la pantalla es baja (iPhone SE).
    var escala: CGFloat = 1

    @Environment(\.accessibilityReduceMotion) private var reducirMovimiento
    @Environment(\.mascotaAnimacionPermitida) private var animacionPermitida
    @State private var desde: Date?

    var body: some View {
        Group {
            if let desde {
                TimelineView(.animation) { linea in
                    escena(segundo: linea.date.timeIntervalSince(desde))
                }
            } else {
                escena(segundo: 0)
            }
        }
        .scaleEffect(escala)
        .frame(width: CaidaEnLaAlcancia.escena.width * escala, height: CaidaEnLaAlcancia.escena.height * escala)
        .accessibilityHidden(true)
        .onAppear {
            guard CaidaEnLaAlcancia.pasa(yaPaso: yaCayeron, permitida: animacionPermitida,
                                         reducirMovimiento: reducirMovimiento) else { return }
            desde = Date()
            yaCayeron = true
        }
        .task(id: desde) {
            guard desde != nil else { return }
            do {
                try await Task.sleep(for: .seconds(CaidaEnLaAlcancia.duracion))
            } catch {
                return
            }
            desde = nil
        }
    }

    private func escena(segundo t: Double) -> some View {
        BandejaAlcanciaEscena(segundo: t)
            .frame(width: CaidaEnLaAlcancia.escena.width, height: CaidaEnLaAlcancia.escena.height)
    }
}

/// Un instante de la caída.
private struct BandejaAlcanciaEscena: View {
    let segundo: Double

    @Environment(\.yalaTheme) private var theme
    @Environment(\.colorScheme) private var esquema

    var body: some View {
        ZStack(alignment: .topLeading) {
            HaloDeLaGota(ancho: 300, alto: 240, color: theme.accent, sobreOscuro: esquema == .dark)
                .offset(x: 6, y: 20)
            LienzoDeLaGota(estado: .loHizo, lado: CaidaEnLaAlcancia.ladoGota, paleta: MascotaPaleta(tema: theme),
                           pose: CaidaEnLaAlcancia.gota(segundo: segundo))
                .offset(x: CaidaEnLaAlcancia.sitioGota.x, y: CaidaEnLaAlcancia.sitioGota.y)
            ForEach(FichaDeLaBandeja.allCases) { ficha in
                let donde = CaidaEnLaAlcancia.ficha(ficha, segundo: segundo)
                FichaVista(ficha: ficha)
                    .scaleEffect(donde.escala)
                    .opacity(donde.opacidad)
                    .offset(x: ficha.sitio.x + donde.x, y: ficha.sitio.y + donde.y)
            }
        }
    }
}

private struct FichaVista: View {
    let ficha: FichaDeLaBandeja

    var body: some View {
        let forma = RoundedRectangle(cornerRadius: DS.Radius.card, style: .continuous)
        Image(systemName: ficha.simbolo)
            // Tamaño fijo: va dentro de una ficha que no crece con el texto.
            .font(.system(size: 21, weight: .regular))
            .foregroundStyle(.white)
            .frame(width: CaidaEnLaAlcancia.ladoFicha, height: CaidaEnLaAlcancia.ladoFicha)
            .background(ficha.color, in: forma)
            .overlay {
                // El gris de Apple Pay casi se pierde sobre el fondo oscuro.
                if ficha == .applePay { forma.strokeBorder(.white.opacity(0.22), lineWidth: 1) }
            }
    }
}
