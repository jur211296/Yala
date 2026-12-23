//
//  LiveActivities24Tarjetas.swift
//  YalaWidgets
//
//  Las tarjetas de Live Activities 2.4: Apple Pay, correo del banco, pago planificado, presupuesto y voz. Todas pintan el mismo
//  `TarjetaVivaEstado`, que arma la app; aquí solo se decide cómo se ve en la pantalla bloqueada y en la isla.
//
//  La cara es la de Yala (propuesta B «Tarjeta índigo», decisión de Jürgen del 13-dic-2026, card YAL-421): en la
//  pantalla bloqueada, el degradado índigo del icono con el logo escrito «yala» y todo el texto en blanco; en la isla, el
//  logo en la compacta y la expandida y el icono en la mínima. Lo que falta va en ámbar sólido; nada negativo en la
//  pantalla bloqueada (el rosa solo lo pone la barra de un presupuesto pasado).
//
//  Yala IA va junto al logo (punto 27 de la mascota, card YAL-454) en la de voz, la de Apple Pay y la del pago
//  planificado, si la preferencia estaba encendida al abrirla (`TarjetaVivaMascota`). La de presupuesto, como estaba.
//
//  Una tarjeta pasada de tiempo (`isStale`) ya no ofrece botones: su aviso de respaldo ya salió y la acción vive ahí.
//
//  Las de Apple Pay y el correo enseñan «Se va en m:ss» junto al logo mientras esperan (`TarjetaVivaCuentaRegresiva`, card
//  YAL-650), y la de Apple Pay que completó el correo, su título y la marca «Apple Pay + correo» (`TarjetaVivaUnida`).
//

import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

// MARK: - Las cuatro configuraciones

struct TarjetaApplePayLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TarjetaApplePayAtributos.self) { contexto in
            TarjetaVivaPantalla(estado: TarjetaVivaTextos.unida(contexto.state), referencia: contexto.attributes.referencia,
                                pasada: contexto.isStale,
                                mascota: Self.mascota(contexto.state, contexto.attributes),
                                seVaEn: contexto.attributes.seVaEn)
        } dynamicIsland: { contexto in
            TarjetaVivaIsla.isla(estado: TarjetaVivaTextos.unida(contexto.state), referencia: contexto.attributes.referencia,
                                 pasada: contexto.isStale, mascota: Self.mascota(contexto.state, contexto.attributes))
        }
    }

    static func mascota(_ estado: TarjetaVivaEstado, _ atributos: TarjetaApplePayAtributos) -> MascotaEstado? {
        TarjetaVivaMascota.cara(.bandeja, estado: estado, visible: atributos.mascota)
    }
}

/// El gasto del correo del banco (card YAL-561): la cara de Apple Pay tal cual. La abre el servidor con un push.
struct TarjetaBancoCorreoLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TarjetaBancoCorreoAtributos.self) { contexto in
            TarjetaVivaPantalla(estado: Self.estado(contexto.state, contexto.attributes),
                                referencia: contexto.attributes.referencia, pasada: contexto.isStale,
                                mascota: Self.mascota(contexto.state, contexto.attributes),
                                seVaEn: contexto.attributes.seVaEn)
        } dynamicIsland: { contexto in
            TarjetaVivaIsla.isla(estado: Self.estado(contexto.state, contexto.attributes),
                                 referencia: contexto.attributes.referencia, pasada: contexto.isStale,
                                 mascota: Self.mascota(contexto.state, contexto.attributes))
        }
    }

    static func estado(_ estado: TarjetaVivaEstado, _ atributos: TarjetaBancoCorreoAtributos) -> TarjetaVivaEstado {
        TarjetaBancoCorreoReferencia.conEnlacesDeLaApp(estado, referencia: atributos.referencia)
    }

    static func mascota(_ estado: TarjetaVivaEstado, _ atributos: TarjetaBancoCorreoAtributos) -> MascotaEstado? {
        TarjetaVivaMascota.cara(.bandeja, estado: estado, visible: atributos.mascota)
    }
}

struct TarjetaPagoLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TarjetaPagoAtributos.self) { contexto in
            TarjetaVivaPantalla(estado: contexto.state, referencia: Self.referencia(contexto.attributes),
                                pasada: contexto.isStale,
                                mascota: Self.mascota(contexto.state, contexto.attributes))
        } dynamicIsland: { contexto in
            TarjetaVivaIsla.isla(estado: contexto.state, referencia: Self.referencia(contexto.attributes),
                                 pasada: contexto.isStale, mascota: Self.mascota(contexto.state, contexto.attributes))
        }
    }

    static func mascota(_ estado: TarjetaVivaEstado, _ atributos: TarjetaPagoAtributos) -> MascotaEstado? {
        TarjetaVivaMascota.cara(.registros, estado: estado, visible: atributos.mascota)
    }

    /// La app guarda en `pagoID` la referencia entera (`LiveActivities24Pago.referencia`: `<uuid>|<vencimiento>`), que
    /// es lo que esperan los intents de los botones.
    static func referencia(_ atributos: TarjetaPagoAtributos) -> String { atributos.pagoID }
}

/// Yala ya no abre esta tarjeta (YAL-689). Se conserva para que la que dejó abierta una versión anterior siga viéndose bien
/// hasta que la app vuelva delante y la cierre (`LiveActivities24Gestor.barrer`).
struct TarjetaPresupuestoLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TarjetaPresupuestoAtributos.self) { contexto in
            TarjetaVivaPantalla(estado: contexto.state, referencia: contexto.attributes.presupuestoID,
                                pasada: contexto.isStale)
        } dynamicIsland: { contexto in
            TarjetaVivaIsla.isla(estado: contexto.state, referencia: contexto.attributes.presupuestoID,
                                 pasada: contexto.isStale)
        }
    }
}

struct TarjetaVozLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TarjetaVozAtributos.self) { contexto in
            TarjetaVivaPantalla(estado: contexto.state, referencia: contexto.attributes.sesion, pasada: false,
                                mascota: Self.mascota(contexto.state, contexto.attributes))
        } dynamicIsland: { contexto in
            TarjetaVivaIsla.isla(estado: contexto.state, referencia: contexto.attributes.sesion, pasada: false,
                                 mascota: Self.mascota(contexto.state, contexto.attributes))
        }
    }

    static func mascota(_ estado: TarjetaVivaEstado, _ atributos: TarjetaVozAtributos) -> MascotaEstado? {
        TarjetaVivaMascota.cara(.voz, estado: estado, visible: atributos.mascota)
    }
}

// MARK: - Textos que pone la extensión

/// Los pocos textos que no llegan resueltos de la app: la marca de la tarjeta unida la manda el servidor, que no traduce,
/// y la cuenta regresiva es un contador del sistema. Van en el idioma del sistema (tabla `LiveActivities24` de la
/// extensión).
enum TarjetaVivaTextos {
    static let textoDeLaMarca = String(localized: "liveActivities24.unida.marca", table: "LiveActivities24")

    static func unida(_ estado: TarjetaVivaEstado) -> TarjetaVivaEstado {
        guard estado.unida == true else { return estado }
        return TarjetaVivaUnida.presentar(
            estado,
            titulo: String(localized: "liveActivities24.applePay.confirmado.titulo", table: "LiveActivities24"),
            marca: textoDeLaMarca)
    }

    /// La marca que no se recorta, solo en la tarjeta unida.
    static func marca(_ estado: TarjetaVivaEstado) -> String? {
        estado.unida == true && !estado.terminado ? textoDeLaMarca : nil
    }
}

// MARK: - Colores

enum TarjetaVivaColor {
    /// La barra y el porcentaje del presupuesto: verde; naranja desde el 90 %; rosa al pasarse.
    static func tramo(_ tramo: TarjetaVivaTramo) -> Color {
        switch tramo {
        case .bien: WidgetColors.success
        case .cerca: WidgetColors.warning
        case .pasado: WidgetColors.hotPink
        }
    }
}

/// Dónde se pinta una pieza: sobre el índigo de la pantalla bloqueada o sobre el negro de la isla. Cambia el relleno de
/// las etiquetas, de los botones secundarios y del carril de la barra.
enum TarjetaVivaSuperficie {
    case indigo
    case isla

    var relleno: Color {
        switch self {
        case .indigo: WidgetColors.tarjetaVivaRelleno
        case .isla: WidgetColors.islaRelleno
        }
    }
}

// MARK: - La marca

/// El logo escrito «yala» (`YalaLogo`, copia exacta del de la app; letras blancas, sirve sobre índigo y sobre negro).
/// El SVG trae margen: el glifo ocupa el 32 % del ancho, centrado, y el 78 % de arriba del alto (medido con magick el
/// 13-dic-2026). Se pinta al alto pedido y se recorta al glifo, para que se alinee con el borde como el resto.
struct TarjetaVivaLogo: View {
    let alto: CGFloat

    /// Ancho y alto del glifo, en altos del SVG.
    private static let anchoDelGlifo: CGFloat = 0.98
    private static let altoDelGlifo: CGFloat = 0.8

    var body: some View {
        Image("YalaLogo")
            .resizable()
            .scaledToFit()
            .frame(width: alto * 3, height: alto)
            .frame(width: alto * Self.anchoDelGlifo, height: alto * Self.altoDelGlifo, alignment: .top)
            .clipped()
            .accessibilityHidden(true)
    }
}

/// El icono de Yala (`YalaIconBranded`, copia del de la app), con las esquinas del icono de la pantalla de inicio.
struct TarjetaVivaIconoYala: View {
    let lado: CGFloat

    var body: some View {
        Image("YalaIconBranded")
            .resizable()
            .scaledToFit()
            .frame(width: lado, height: lado)
            .clipShape(RoundedRectangle(cornerRadius: lado * 0.25, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// Yala IA junto al logo (punto 27 de la mascota, card YAL-454). Quieta siempre: una Live Activity no anima, y la pose
/// quieta es la cara del gesto, la misma que con «Reducir movimiento». Tamaño fijo: no crece con el texto, porque iOS
/// topa la tarjeta en 160 pt. Para VoiceOver es decoración (la oculta el componente).
struct TarjetaVivaMascotaVista: View {
    let estado: MascotaEstado
    let lado: CGFloat
    var encuadre: MascotaEncuadre = .completo

    /// Los lados: en la pantalla bloqueada y en la isla expandida, el lienzo entero (la Gota y el objeto del estado);
    /// en la isla compacta, solo el cuerpo, donde el objeto no se leería.
    static let ladoPantalla: CGFloat = 36
    /// En la isla expandida, a la altura del glifo del logo (32 × 0,8): más alta, la fila crecía y empujaba los botones.
    static let ladoIslaExpandida: CGFloat = 26
    static let ladoIslaCompacta: CGFloat = 20

    var body: some View {
        MascotaGota(estado: estado, lado: lado, paleta: .maqueta, animada: false, encuadre: encuadre,
                    creceConTexto: false)
    }
}

// MARK: - Pantalla bloqueada

/// La tarjeta en la pantalla bloqueada. iOS le da como mucho 160 pt de alto y recorta lo que sobra por arriba y por
/// abajo (medido en el simulador: el recibo de Apple Pay perdía la cabecera y medio botón). Por eso el logo ocupa el
/// sitio que tenía el icono, en la fila de la cifra, y el título y el detalle van en UNA línea; «Yala · Apple Pay» se
/// dice a VoiceOver en vez de pintarse. Con texto de accesibilidad el aire de arriba y de abajo baja a `sm`: con `md`,
/// la de Apple Pay medía 167,5 pt (medido el 13-dic-2026 en el iPhone 17 Pro; con `sm`, por debajo de 160).
struct TarjetaVivaPantalla: View {
    let estado: TarjetaVivaEstado
    let referencia: String
    let pasada: Bool
    /// La cara de Yala IA junto al logo, o `nil` (presupuesto, o la mascota apagada): la tarjeta de siempre.
    var mascota: MascotaEstado? = nil
    /// Cuándo se va (Apple Pay y correo), en segundos desde 1970. `nil`: sin cuenta regresiva.
    var seVaEn: Double? = nil

    @Environment(\.dynamicTypeSize) private var tamanoDelTexto

    var body: some View {
        VStack(alignment: .leading, spacing: WidgetDS.Spacing.sm) {
            VStack(alignment: .leading, spacing: WidgetDS.Spacing.xs) {
                TarjetaVivaCabecera(estado: estado, mascota: mascota,
                                    seVaEn: TarjetaVivaCuentaRegresiva.fin(seVaEn: seVaEn, estado: estado, pasada: pasada))
                TarjetaVivaLinea(estado: estado)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(estado.cabecera). \(estado.resumenAccesible)")
            if !estado.pildoras.isEmpty {
                TarjetaVivaPildoras(pildoras: estado.pildoras, superficie: .indigo, marcaFija: TarjetaVivaTextos.marca(estado))
            }
            if let progreso = estado.progreso, let tramo = estado.tramo {
                TarjetaVivaBarra(progreso: progreso, color: TarjetaVivaColor.tramo(tramo), carril: .indigo)
            }
            if !pasada, !estado.botones.isEmpty {
                TarjetaVivaBotones(botones: estado.botones, referencia: referencia, superficie: .indigo)
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, WidgetDS.Spacing.lg)
        .padding(.vertical, tamanoDelTexto.isAccessibilitySize ? WidgetDS.Spacing.sm : WidgetDS.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LinearGradient(colors: [WidgetColors.tarjetaVivaArriba, WidgetColors.tarjetaVivaAbajo],
                                   startPoint: .topLeading, endPoint: .bottomTrailing))
        .activityBackgroundTint(WidgetColors.tarjetaVivaAbajo)
        .activitySystemActionForegroundColor(.white)
        .widgetURL(estado.enlace.flatMap(URL.init(string:)))
    }
}

/// El logo a la izquierda y, a la derecha, la cifra (monto, %), el reloj de la voz o «✓» si algo quedó hecho. El reloj
/// corre solo, sin actualizar la tarjeta. La cuenta regresiva va en esta fila, a la izquierda de la cifra: la tarjeta ya
/// mide 155 de los 160 pt que iOS le deja, y otra fila se recortaba (medido el 21-dic-2026 en el iPhone 17 Pro).
struct TarjetaVivaCabecera: View {
    let estado: TarjetaVivaEstado
    var mascota: MascotaEstado? = nil
    /// Hasta cuándo cuenta «Se va en…», ya resuelto (`TarjetaVivaCuentaRegresiva.fin`). `nil`: no se enseña.
    var seVaEn: Date? = nil

    var body: some View {
        HStack(alignment: .center, spacing: WidgetDS.Spacing.sm) {
            TarjetaVivaLogo(alto: WidgetDS.Icon.badgeLarge)
            if let mascota {
                TarjetaVivaMascotaVista(estado: mascota, lado: TarjetaVivaMascotaVista.ladoPantalla)
            }
            Spacer(minLength: WidgetDS.Spacing.sm)
            if let seVaEn { TarjetaVivaCuentaRegresivaVista(fin: seVaEn) }
            derecha
        }
    }

    @ViewBuilder
    private var derecha: some View {
        if estado.relojDesde != nil || estado.relojPausado != nil {
            TarjetaVivaReloj(estado: estado)
                .font(WidgetDS.Typography.title2.monospacedDigit())
        } else if !estado.cifra.isEmpty {
            Text(estado.cifra)
                .font(.system(.title2, design: .rounded).weight(.bold).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        } else if TarjetaVivaIsla.hecho(estado) {
            Image(systemName: "checkmark.circle.fill")
                .font(WidgetDS.Typography.title3)
                .accessibilityHidden(true)
        }
    }
}

/// El título y el detalle en una línea: el título en negrita manda y el detalle se corta con «…» si no cabe.
struct TarjetaVivaLinea: View {
    let estado: TarjetaVivaEstado

    var body: some View {
        HStack(spacing: WidgetDS.Spacing.xs) {
            Text(estado.titulo)
                .font(WidgetDS.Typography.subheadlineEmphasized)
                .lineLimit(1)
                .layoutPriority(1)
            if !estado.detalle.isEmpty {
                Text(verbatim: "· \(estado.detalle)")
                    .font(WidgetDS.Typography.subheadline)
                    .lineLimit(1)
            }
        }
    }
}

struct TarjetaVivaReloj: View {
    let estado: TarjetaVivaEstado

    var body: some View {
        if let desde = estado.relojDesde {
            // Contador explícito (m:ss), con un tope de 3 h: con `style: .timer` la pantalla bloqueada lo resumió una vez
            // a «<1 minuto». Sin `.fixedSize()`: un contador no tiene ancho propio, y fijado dejó la tarjeta vacía.
            Text(timerInterval: desde...desde.addingTimeInterval(3 * 3600), countsDown: false)
                .multilineTextAlignment(.trailing)
        } else if let parado = estado.relojPausado {
            Text(parado)
        }
    }
}

/// «Se va en 4:58», en pequeño y atenuado: informa, no apura. Contador explícito (m:ss) como el de la voz, porque con
/// `style: .timer` la pantalla bloqueada lo resumió una vez a «<1 minuto» (y el 21-dic-2026, a «4…»). El contador va
/// como vista propia, con el ancho de «0:00», para que no se coma la fila; por eso la frase va en dos trozos, lo de
/// antes y lo de después del contador, que en japonés y chino van detrás. Con la pantalla bloqueada y atenuada iOS pinta
/// los segundos como «4:--» y los vuelve a pintar al despertarla (medido el 21-dic-2026 en el iPhone 17 Pro, iOS 27.2).
/// VoiceOver no lo lee: la cabecera se lee como un bloque, con el resumen de la tarjeta.
struct TarjetaVivaCuentaRegresivaVista: View {
    let fin: Date

    private static let antes = String(localized: "liveActivities24.seVaEn.antes", table: "LiveActivities24")
    private static let despues = String(localized: "liveActivities24.seVaEn.despues", table: "LiveActivities24")

    var body: some View {
        HStack(spacing: WidgetDS.Spacing.xxs) {
            if !Self.antes.isEmpty { Text(Self.antes).lineLimit(1) }
            // Un contador no tiene ancho propio y se come la fila: se mide con «0:00» oculto y se pinta encima.
            Text(verbatim: "0:00").hidden().overlay(alignment: .leading) {
                // `min`: si la tarjeta se pinta justo en su fin, el reloj ya pasó el `fin` que se comprobó antes, y un
                // intervalo al revés detiene la extensión.
                Text(timerInterval: min(Date.now, fin)...fin, countsDown: true)
            }
            if !Self.despues.isEmpty { Text(Self.despues).lineLimit(1) }
        }
        .font(WidgetDS.Typography.captionMono)
        .foregroundStyle(.white.opacity(0.75))
    }
}

/// Las etiquetas: lo que falta («saber») en ámbar sólido; lo demás, en el relleno de la superficie con texto blanco.
struct TarjetaVivaPildoras: View {
    let pildoras: [TarjetaVivaPildora]
    let superficie: TarjetaVivaSuperficie
    /// La tarjeta unida (card YAL-650): sus tres etiquetas (cuenta, categoría y la marca) se quedan en UNA fila y, si no
    /// caben, se recortan con «…» la cuenta y la categoría, nunca la marca. Apiladas, la tarjeta pasaba de los 160 pt
    /// y iOS le cortaba el botón (medido el 21-dic-2026 en el iPhone 17 Pro).
    var marcaFija: String? = nil

    var body: some View {
        // Las etiquetas pasan a la línea siguiente si no caben (idiomas largos, texto grande).
        ViewThatFits(in: .horizontal) {
            HStack(spacing: WidgetDS.Spacing.xs) { etiquetas }
            if marcaFija != nil {
                HStack(spacing: WidgetDS.Spacing.xs) { etiquetas }.fixedSize(horizontal: false, vertical: true)
            } else {
                VStack(alignment: .leading, spacing: WidgetDS.Spacing.xs) { etiquetas }
            }
        }
    }

    @ViewBuilder
    private var etiquetas: some View {
        ForEach(Array(pildoras.enumerated()), id: \.offset) { _, pildora in
            let aviso = pildora.tono == .saber
            Text(pildora.texto)
                .font(WidgetDS.Typography.labelSmall)
                .lineLimit(1)
                .foregroundStyle(aviso ? WidgetColors.tarjetaVivaAvisoTexto : Color.white)
                .padding(.horizontal, WidgetDS.Spacing.sm)
                .padding(.vertical, WidgetDS.Spacing.xxs)
                .background(aviso ? WidgetColors.tarjetaVivaAviso : superficie.relleno, in: Capsule())
                .layoutPriority(pildora.texto == marcaFija ? 1 : 0)
        }
    }
}

/// La barra del presupuesto, para la tarjeta que dejó abierta una versión anterior.
struct TarjetaVivaBarra: View {
    let progreso: Double
    let color: Color
    let carril: TarjetaVivaSuperficie

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(carril.relleno)
                Capsule().fill(color).frame(width: proxy.size.width * min(1, max(0, progreso)))
            }
        }
        .frame(height: WidgetDS.Chart.totalBarHeight)
        .accessibilityHidden(true)
    }
}

struct TarjetaVivaBotones: View {
    let botones: [TarjetaVivaBoton]
    let referencia: String
    let superficie: TarjetaVivaSuperficie

    var body: some View {
        HStack(spacing: WidgetDS.Spacing.sm) {
            ForEach(Array(botones.enumerated()), id: \.offset) { _, boton in
                TarjetaVivaBotonVista(boton: boton, referencia: referencia, superficie: superficie)
            }
        }
    }
}

/// El principal, blanco con texto índigo (8,8:1); los demás, en el relleno de la superficie con texto blanco.
struct TarjetaVivaBotonVista: View {
    let boton: TarjetaVivaBoton
    let referencia: String
    let superficie: TarjetaVivaSuperficie

    var body: some View {
        accion
            .buttonStyle(.plain)
            .accessibilityLabel(boton.etiquetaAccesible)
    }

    @ViewBuilder
    private var accion: some View {
        switch boton.accion {
        case .abrir:
            if let enlace = boton.enlace, let url = URL(string: enlace) {
                Link(destination: url) { etiqueta }
            }
        case .guardarApplePay: Button(intent: GuardarApplePayLiveIntent(referencia: referencia)) { etiqueta }
        case .deshacerApplePay: Button(intent: DeshacerApplePayLiveIntent(referencia: referencia)) { etiqueta }
        case .guardarCorreo: Button(intent: GuardarCorreoLiveIntent(referencia: referencia)) { etiqueta }
        case .marcarPagado: Button(intent: MarcarPagadoLiveIntent(referencia: referencia)) { etiqueta }
        case .deshacerPago: Button(intent: DeshacerPagoLiveIntent(referencia: referencia)) { etiqueta }
        case .vozListo: Button(intent: VozListoLiveIntent(referencia: referencia)) { etiqueta }
        case .vozCancelar: Button(intent: VozCancelarLiveIntent(referencia: referencia)) { etiqueta }
        case .vozSeguir: Button(intent: VozSeguirLiveIntent(referencia: referencia)) { etiqueta }
        }
    }

    private var etiqueta: some View {
        Text(boton.titulo)
            .font(WidgetDS.Typography.subheadlineEmphasized)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .foregroundStyle(boton.principal ? WidgetColors.indigoFill : Color.white)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(boton.principal ? Color.white : superficie.relleno,
                        in: RoundedRectangle(cornerRadius: WidgetDS.Radius.md))
    }
}

// MARK: - Isla

enum TarjetaVivaIsla {
    static func isla(estado: TarjetaVivaEstado, referencia: String, pasada: Bool,
                     mascota: MascotaEstado? = nil) -> DynamicIsland {
        DynamicIsland {
            DynamicIslandExpandedRegion(.leading) {
                HStack(spacing: WidgetDS.Spacing.xs) {
                    TarjetaVivaLogo(alto: WidgetDS.Icon.badgeMedium)
                    if let mascota {
                        TarjetaVivaMascotaVista(estado: mascota, lado: TarjetaVivaMascotaVista.ladoIslaExpandida)
                    }
                }
            }
            DynamicIslandExpandedRegion(.trailing) {
                derechaEntera(estado)
                    .font(.system(.title3, design: .rounded).weight(.bold).monospacedDigit())
            }
            DynamicIslandExpandedRegion(.bottom) {
                VStack(alignment: .leading, spacing: WidgetDS.Spacing.sm) {
                    // Título y detalle en UNA línea, como en la pantalla bloqueada: la isla expandida también topa
                    // en 160 pt, y en dos líneas el recibo de Apple Pay cortaba los botones por abajo (medido en el
                    // simulador el 15-dic-2026, con y sin Yala IA).
                    TarjetaVivaLinea(estado: estado)
                    if !estado.pildoras.isEmpty {
                        TarjetaVivaPildoras(pildoras: estado.pildoras, superficie: .isla,
                                            marcaFija: TarjetaVivaTextos.marca(estado))
                    }
                    if let progreso = estado.progreso, let tramo = estado.tramo {
                        TarjetaVivaBarra(progreso: progreso, color: TarjetaVivaColor.tramo(tramo), carril: .isla)
                    }
                    if !pasada, !estado.botones.isEmpty {
                        TarjetaVivaBotones(botones: estado.botones, referencia: referencia, superficie: .isla)
                    }
                }
            }
        } compactLeading: {
            // Un lado de la isla compacta mide ~52 × 37 pt, y con poco ancho Apple pide que quepa en un círculo de
            // 28 pt. El logo con la mascota al lado medía ~48 y la cifra a la derecha ~64: la píldora salía recortada
            // («ala», media mascota y «20.00» apretado; captura de Jürgen del 21-dic-2026, card YAL-665). Por eso un
            // solo elemento por lado: el logo aquí y la mascota a la derecha.
            TarjetaVivaLogo(alto: WidgetDS.Icon.badgeSmall)
        } compactTrailing: {
            derecha(estado, mascota: mascota)
                .font(WidgetDS.Typography.labelSmall.monospacedDigit())
                .frame(maxWidth: ladoCompacto)
        } minimal: {
            TarjetaVivaIconoYala(lado: WidgetDS.Icon.badgeSmall)
        }
        .widgetURL(estado.enlace.flatMap(URL.init(string:)))
        .keylineTint(WidgetColors.primary)
    }

    /// «✓» solo para lo que salió bien (verde = hecho). Un final que no lo es —la voz que no entendió, un «Deshacer»—
    /// termina la tarjeta, pero no lleva la marca de hecho.
    static func hecho(_ estado: TarjetaVivaEstado) -> Bool {
        estado.terminado && estado.tono == .hecho
    }

    /// El ancho tope de la derecha de la isla compacta: el lado más estrecho que da iOS (52 pt en un iPhone de 393 pt
    /// de ancho, guía de Apple de Live Activities) menos el aire hasta el borde.
    static let ladoCompacto: CGFloat = 44

    /// Lo de la derecha de la isla compacta: el reloj de la voz mientras corre, «✓» al terminar bien, o Yala IA. Nunca la
    /// cifra (Jürgen, 21-dic-2026): la isla expandida y la pantalla bloqueada la llevan entera. Sin nada que poner queda
    /// vacía, e iOS esconde ese lado (lo prevé la guía de Apple): la isla queda solo con el logo.
    @ViewBuilder
    static func derecha(_ estado: TarjetaVivaEstado, mascota: MascotaEstado?) -> some View {
        if !estado.terminado, estado.relojDesde != nil || estado.relojPausado != nil {
            TarjetaVivaReloj(estado: estado)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        } else if hecho(estado) {
            Text(verbatim: "✓")
                .foregroundStyle(WidgetColors.success)
        } else if let mascota {
            TarjetaVivaMascotaVista(estado: mascota, lado: TarjetaVivaMascotaVista.ladoIslaCompacta, encuadre: .cuerpo)
        }
    }

    /// Lo de la derecha de la isla expandida, junto al logo: el reloj, la cifra ENTERA (la de la pantalla bloqueada) o
    /// «✓» si algo quedó hecho sin cifra.
    @ViewBuilder
    static func derechaEntera(_ estado: TarjetaVivaEstado) -> some View {
        if !estado.terminado, estado.relojDesde != nil || estado.relojPausado != nil {
            TarjetaVivaReloj(estado: estado)
        } else if !estado.cifra.isEmpty {
            Text(estado.cifra)
                .foregroundStyle(estado.tramo.map(TarjetaVivaColor.tramo) ?? .white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        } else if hecho(estado) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(WidgetColors.success)
                .accessibilityHidden(true)
        }
    }
}
