//
//  GotaDeVozYFoto.swift
//  Yala
//
//  La Gota grande del registro por voz y la que se asoma a la foto que se lee (maquetas D1, C4 y D2 de
//  `docs/propuestas/2026-12-22-maquetas-bandeja-y-esperas/`, card YAL-727).
//
//  Por qué no es `MascotaGota`: allí el gesto sigue el reloj de la app y, como cada paso dura poco, podía caer en el tramo
//  del ciclo en que la Gota está en reposo y sin su objeto. Aquí el gesto empieza a contar al cambiar de estado.
//
//  Con «Reducir movimiento», o dentro de `.mascotaSinAnimar()`, quieta con la cara y el objeto del gesto. Para VoiceOver es
//  decoración. Los tamaños pasan de 64 pt: va con `.mascotaContexto(.bienvenida)`.
//

import SwiftUI

/// Lo que se decide sin pantalla.
enum GotaDeVozYFotoLogica {
    /// En qué segundo de su ciclo empieza el gesto: justo antes de que asome el objeto.
    static let adelanto: Double = 0.7

    static let ladoEscucha: CGFloat = 120
    static let ladoProcesa: CGFloat = 150
    /// Por debajo de esto ya no se le leen los gestos: antes que encoger más, la hoja se desplaza.
    static let ladoMinimo: CGFloat = 64
    /// Lo que ocupa lo demás de cada fase (título, pista, onda, tiempo y frase), a tamaño de texto normal.
    static let restoEscucha: CGFloat = 204
    static let restoProcesa: CGFloat = 120
    /// La onda y el sitio de la frase en vivo con la Gota encima: más bajos que sin ella (64 y 66), como en la maqueta.
    static let altoOnda: CGFloat = 44
    static let altoFrase: CGFloat = 44

    /// El gesto de cada paso de «procesando»: piensa mientras transcribe y entiende, y trae el papel al preparar el registro.
    static func gestoProcesando(paso: Int) -> MascotaEstado {
        paso < 2 ? .pensando : .propone
    }

    /// Preparar el registro es instantáneo: sin esta pausa, el papel no se vería.
    static let pausaAlTraerElPapel: Duration = .milliseconds(800)

    /// El lado que cabe en la hoja: `alto` sin los botones, menos la cabecera (la franja de cortesía) y lo demás de la fase.
    /// Con texto de accesibilidad la hoja va a lo grande y se desplaza: el «grande» de siempre.
    static func lado(base: CGFloat, alto: CGFloat, cabecera: CGFloat, resto: CGFloat, tipoDeLetra: DynamicTypeSize) -> CGFloat {
        if tipoDeLetra.isAccessibilitySize { return min(base, MascotaLado.grande) }
        guard alto > 0 else { return base }
        return min(base, max(ladoMinimo, alto - cabecera - resto))
    }

    static func pose(_ estado: MascotaEstado, segundo t: Double) -> MascotaPose {
        MascotaPose.en(estado, segundo: max(0, t) + adelanto)
    }
}

/// La Gota en un gesto, desde su principio, con su luz detrás.
struct GotaDeVozYFoto: View {
    let estado: MascotaEstado
    let lado: CGFloat
    /// Nivel de la voz, de 0 a 1: la Gota crece un poco con él.
    var nivel: Double = 0

    @Environment(\.accessibilityReduceMotion) private var reducirMovimiento
    @Environment(\.dynamicTypeSize) private var tipoDeLetra
    @Environment(\.mascotaContexto) private var contexto

    var body: some View {
        if let visible = MascotaReglas.ladoVisible(base: lado, contexto: contexto, tipoDeLetra: tipoDeLetra) {
            GestoDeVozYFoto(estado: estado, lado: visible)
                // Cada gesto, su propio reloj.
                .id(estado)
                .scaleEffect(EscuchaConLaVoz.escala(nivel: nivel, reducirMovimiento: reducirMovimiento), anchor: .bottom)
                .animation(reducirMovimiento ? nil : .easeOut(duration: 0.12), value: nivel)
                .background { HaloDeEspera(ancho: visible * 1.75, alto: visible * 1.1) }
                .accessibilityHidden(true)
        }
    }
}

private struct GestoDeVozYFoto: View {
    let estado: MascotaEstado
    let lado: CGFloat

    @Environment(\.yalaTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reducirMovimiento
    @Environment(\.mascotaAnimacionPermitida) private var animacionPermitida
    @State private var desde = Date()

    var body: some View {
        Group {
            if MascotaGota.anima(pedida: true, permitida: animacionPermitida, reducirMovimiento: reducirMovimiento) {
                TimelineView(.animation(minimumInterval: MascotaGota.intervalo)) { linea in
                    lienzo(GotaDeVozYFotoLogica.pose(estado, segundo: linea.date.timeIntervalSince(desde)))
                }
            } else {
                lienzo(.quieta(estado))
            }
        }
        .frame(width: lado, height: lado)
    }

    private func lienzo(_ pose: MascotaPose) -> some View {
        Canvas { ctx, _ in
            MascotaDibujo.pintar(&ctx, lado: lado, estado: estado, pose: pose, paleta: MascotaPaleta(tema: theme),
                                 sombra: true, encuadre: .completo)
        }
    }
}

/// La luz suave detrás de la Gota, del color del tema.
struct HaloDeEspera: View {
    let ancho: CGFloat
    let alto: CGFloat

    @Environment(\.yalaTheme) private var theme
    @Environment(\.colorScheme) private var esquema

    var body: some View {
        EllipticalGradient(colors: [theme.accent.opacity(esquema == .dark ? 0.26 : 0.16), theme.accent.opacity(0)],
                           center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5)
            .frame(width: ancho, height: alto)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

// MARK: - La voz

/// «Transcribiendo…», «Entendiendo tu registro…» y «Preparando tu registro…» con la Gota, y debajo lo que se dijo.
struct VozProcesandoConGota: View {
    let paso: Int
    let titulo: String
    /// La frase en vivo tal como quedó al tocar «Listo». Vacía si el reconocedor no dio ninguna.
    let frase: String
    let lado: CGFloat

    var body: some View {
        VStack(spacing: DS.Spacing.sm) {
            GotaDeVozYFoto(estado: GotaDeVozYFotoLogica.gestoProcesando(paso: paso), lado: lado)
                .padding(.top, DS.Spacing.sm)
            Text(titulo)
                .font(DS.Typography.title3)
                .foregroundStyle(.thPrimaryText)
                .multilineTextAlignment(.center)
                .contentTransition(.opacity)
            if !frase.isEmpty {
                Text(MascotaEsperas3Texto.entreComillas(frase))
                    .font(DS.Typography.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(4)
                    .truncationMode(.head)
                    .accessibilityIdentifier("voice_processing_phrase")
            }
        }
        .frame(maxWidth: .infinity)
        .mascotaContexto(.bienvenida)
    }
}

// MARK: - La foto

/// Dónde van la foto y la Gota que se asoma a ella, en función de la forma de la foto. La maqueta es una foto de 143 × 190
/// en una caja de 300 × 214; con otra forma, la Gota sigue pisando la esquina de abajo a la derecha, el conjunto va centrado
/// y la caja mide lo que él: una foto apaisada no deja aire de más.
struct FotoConGotaMedidas: Equatable {
    static let ancho: CGFloat = 300
    static let fotoMaxima = CGSize(width: 230, height: 190)
    static let ladoGota: CGFloat = 136
    /// Cuánto baja la Gota del borde de la foto, en la maqueta: 78 + 136 − 190.
    static let asoma: CGFloat = 24
    static let giro: Double = -4
    /// Cuánto pisa la Gota la foto, en la maqueta: 44 + 143 − 146.
    static let solape: CGFloat = 41
    /// Hasta dónde llega el cuerpo dentro de su cuadro (158 de 200).
    static let cuerpoHasta: CGFloat = ladoGota * 0.79

    let foto: CGRect
    let gota: CGPoint
    let alto: CGFloat

    init(imagen: CGSize) {
        let proporcion = imagen.width > 0 && imagen.height > 0 ? imagen.width / imagen.height : 143.0 / 190.0
        var ancho = Self.fotoMaxima.height * proporcion
        var alto = Self.fotoMaxima.height
        if ancho > Self.fotoMaxima.width {
            ancho = Self.fotoMaxima.width
            alto = ancho / proporcion
        }
        let conjunto = ancho - Self.solape + Self.cuerpoHasta
        let x = (Self.ancho - conjunto) / 2
        // Una foto más baja que la Gota baja con ella: la Gota nunca se sale por arriba.
        let y = max(0, Self.ladoGota - Self.asoma - alto)
        foto = CGRect(x: x, y: y, width: ancho, height: alto)
        gota = CGPoint(x: x + ancho - Self.solape, y: y + alto + Self.asoma - Self.ladoGota)
        self.alto = y + alto + Self.asoma
    }
}

/// La foto que se lee con la Gota asomada. La comparten la foto de Registros, la de Grupos, «Dividir una boleta» y la foto de
/// práctica. Sin foto todavía, la Gota sola y centrada.
struct FotoConGota: View {
    let image: UIImage?

    @Environment(\.dynamicTypeSize) private var tipoDeLetra

    var body: some View {
        // Encoge si la hoja no da (la franja de cortesía, un iPhone SE); con texto de accesibilidad, el sitio es del texto.
        ViewThatFits(in: .vertical) {
            if !tipoDeLetra.isAccessibilitySize {
                conjunto(escala: 1)
                conjunto(escala: 0.85)
            }
            conjunto(escala: 0.7)
        }
        .mascotaContexto(.bienvenida)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func conjunto(escala: CGFloat) -> some View {
        let gota = GotaDeVozYFoto(estado: .pensando, lado: FotoConGotaMedidas.ladoGota)
        if let image {
            let medidas = FotoConGotaMedidas(imagen: image.size)
            ZStack(alignment: .topLeading) {
                FotoQueSeLee(image: image)
                    .frame(width: medidas.foto.width, height: medidas.foto.height)
                    // Cada foto de una tanda empieza su barrido.
                    .id(ObjectIdentifier(image))
                    .rotationEffect(.degrees(FotoConGotaMedidas.giro))
                    .offset(x: medidas.foto.minX, y: medidas.foto.minY)
                gota.offset(x: medidas.gota.x, y: medidas.gota.y)
            }
            .frame(width: FotoConGotaMedidas.ancho, height: medidas.alto, alignment: .topLeading)
            .scaleEffect(escala)
            .frame(width: FotoConGotaMedidas.ancho * escala, height: medidas.alto * escala)
        } else {
            gota.scaleEffect(escala)
                .frame(width: FotoConGotaMedidas.ladoGota * escala, height: FotoConGotaMedidas.ladoGota * escala)
        }
    }
}

/// La foto con la línea del color del tema que la recorre. Sin línea con «Reducir movimiento».
private struct FotoQueSeLee: View {
    let image: UIImage

    @Environment(\.yalaTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reducirMovimiento
    @State private var baja = false

    var body: some View {
        Image(uiImage: image)
            .resizable()
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous))
            .overlay {
                if !reducirMovimiento {
                    GeometryReader { proxy in
                        Capsule()
                            .fill(theme.accent)
                            .frame(height: 3)
                            .shadow(color: theme.accent.opacity(0.8), radius: 8)
                            .offset(y: baja ? proxy.size.height - 3 : 0)
                    }
                }
            }
            .shadow(color: .black.opacity(0.25), radius: 12, y: 6)
            .animation(baja ? .easeInOut(duration: 1.6).repeatForever(autoreverses: true) : nil, value: baja)
            .animaSoloVisible($baja, si: !reducirMovimiento)
    }
}
