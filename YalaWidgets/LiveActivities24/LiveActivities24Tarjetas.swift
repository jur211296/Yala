//
//  LiveActivities24Tarjetas.swift
//  YalaWidgets
//
//  Las cuatro tarjetas de Live Activities 2.4 (recibo A1): Apple Pay, pago planificado, presupuesto y voz. Las cuatro
//  pintan el mismo `TarjetaVivaEstado`, que arma la app; aquí solo se decide cómo se ve en la pantalla bloqueada y en la
//  isla. Colores de `WidgetColors`: índigo = hacer algo, ámbar = saber, verde = hecho; nada negativo en la pantalla
//  bloqueada (el rosa solo lo pone la barra de un presupuesto pasado).
//
//  Una tarjeta pasada de tiempo (`isStale`) ya no ofrece botones: su aviso de respaldo ya salió y la acción vive ahí.
//

import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

// MARK: - Las cuatro configuraciones

struct TarjetaApplePayLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TarjetaApplePayAtributos.self) { contexto in
            TarjetaVivaPantalla(estado: contexto.state, referencia: contexto.attributes.referencia,
                                pasada: contexto.isStale)
        } dynamicIsland: { contexto in
            TarjetaVivaIsla.isla(estado: contexto.state, referencia: contexto.attributes.referencia,
                                 pasada: contexto.isStale)
        }
    }
}

struct TarjetaPagoLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TarjetaPagoAtributos.self) { contexto in
            TarjetaVivaPantalla(estado: contexto.state, referencia: Self.referencia(contexto.attributes),
                                pasada: contexto.isStale)
        } dynamicIsland: { contexto in
            TarjetaVivaIsla.isla(estado: contexto.state, referencia: Self.referencia(contexto.attributes),
                                 pasada: contexto.isStale)
        }
    }

    /// La app guarda en `pagoID` la referencia entera (`LiveActivities24Pago.referencia`: `<uuid>|<vencimiento>`), que
    /// es lo que esperan los intents de los botones.
    static func referencia(_ atributos: TarjetaPagoAtributos) -> String { atributos.pagoID }
}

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
            TarjetaVivaPantalla(estado: contexto.state, referencia: contexto.attributes.sesion, pasada: false)
        } dynamicIsland: { contexto in
            TarjetaVivaIsla.isla(estado: contexto.state, referencia: contexto.attributes.sesion, pasada: false)
        }
    }
}

// MARK: - Colores

enum TarjetaVivaColor {
    /// El color del icono y del fondo de las etiquetas: rellenos e iconos, nunca texto (regla de widgets: el texto de
    /// color solo con los tokens AA).
    static func tono(_ tono: TarjetaVivaTono) -> Color {
        switch tono {
        case .accion: WidgetColors.accentText
        case .saber: WidgetColors.warning
        case .hecho: WidgetColors.success
        }
    }

    /// El color del icono en la isla, que siempre es negra.
    static func tonoEnIsla(_ tono: TarjetaVivaTono) -> Color {
        switch tono {
        case .accion: WidgetColors.accentText
        case .saber: WidgetColors.warning
        case .hecho: WidgetColors.success
        }
    }

    /// La barra y el porcentaje del presupuesto: verde; naranja desde el 90 %; rosa al pasarse.
    static func tramo(_ tramo: TarjetaVivaTramo) -> Color {
        switch tramo {
        case .bien: WidgetColors.success
        case .cerca: WidgetColors.warning
        case .pasado: WidgetColors.hotPink
        }
    }
}

// MARK: - Pantalla bloqueada

/// La tarjeta en la pantalla bloqueada. iOS le da como mucho 160 pt de alto y recorta lo que sobra por arriba y por
/// abajo (medido en el simulador: el recibo de Apple Pay perdía la cabecera y medio botón). Por eso el icono, el título
/// y la cifra van en UNA fila, y «Yala · Apple Pay» se dice a VoiceOver en vez de pintarse.
struct TarjetaVivaPantalla: View {
    let estado: TarjetaVivaEstado
    let referencia: String
    let pasada: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: WidgetDS.Spacing.sm) {
            VStack(alignment: .leading, spacing: WidgetDS.Spacing.xxs) {
                TarjetaVivaTitulo(estado: estado)
                if !estado.detalle.isEmpty {
                    Text(estado.detalle)
                        .font(WidgetDS.Typography.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(estado.cabecera). \(estado.resumenAccesible)")
            if !estado.pildoras.isEmpty { TarjetaVivaPildoras(pildoras: estado.pildoras) }
            if let progreso = estado.progreso, let tramo = estado.tramo {
                TarjetaVivaBarra(progreso: progreso, color: TarjetaVivaColor.tramo(tramo))
            }
            if !pasada, !estado.botones.isEmpty {
                TarjetaVivaBotones(botones: estado.botones, referencia: referencia)
            }
        }
        .padding(.horizontal, WidgetDS.Spacing.lg)
        .padding(.vertical, WidgetDS.Spacing.md)
        .activityBackgroundTint(WidgetColors.cardTop)
        .activitySystemActionForegroundColor(WidgetColors.accentText)
        .widgetURL(estado.enlace.flatMap(URL.init(string:)))
    }
}

/// El icono de nivel en su cuadro: índigo = acción, ámbar = saber, verde = hecho.
struct TarjetaVivaIcono: View {
    let estado: TarjetaVivaEstado

    var body: some View {
        Image(systemName: estado.icono)
            .font(WidgetDS.Typography.labelSmall)
            .foregroundStyle(TarjetaVivaColor.tono(estado.tono))
            .frame(width: WidgetDS.Icon.badgeSmall, height: WidgetDS.Icon.badgeSmall)
            .background(TarjetaVivaColor.tono(estado.tono).opacity(WidgetDS.Card.fillShade),
                        in: RoundedRectangle(cornerRadius: WidgetDS.Radius.sm))
            .accessibilityHidden(true)
    }
}

/// Icono, título y, a la derecha, la cifra (monto, %), el reloj de la voz o «✓» si algo quedó hecho. El reloj corre
/// solo, sin actualizar la tarjeta.
struct TarjetaVivaTitulo: View {
    let estado: TarjetaVivaEstado

    var body: some View {
        HStack(alignment: .center, spacing: WidgetDS.Spacing.sm) {
            TarjetaVivaIcono(estado: estado)
            Text(estado.titulo)
                .font(WidgetDS.Typography.headline)
                .lineLimit(2)
                .layoutPriority(conReloj ? 1 : 0)
            Spacer(minLength: WidgetDS.Spacing.sm)
            // La cifra manda: el título parte en dos líneas antes de cortar el % o el monto. El reloj, al revés: un
            // contador no tiene ancho propio y, con prioridad, se comía el título («Escuchando…» desaparecía).
            derecha
                .layoutPriority(conReloj ? 0 : 1)
        }
    }

    private var conReloj: Bool { estado.relojDesde != nil || estado.relojPausado != nil }

    @ViewBuilder
    private var derecha: some View {
        if estado.relojDesde != nil || estado.relojPausado != nil {
            TarjetaVivaReloj(estado: estado)
                .font(WidgetDS.Typography.title2.monospacedDigit())
        } else if !estado.cifra.isEmpty {
            Text(estado.cifra)
                .font(.system(.title2, design: .rounded).weight(.bold).monospacedDigit())
                .foregroundStyle(.primary)
                .lineLimit(1)
                .fixedSize()
        } else if TarjetaVivaIsla.hecho(estado) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(WidgetColors.success)
                .accessibilityHidden(true)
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

struct TarjetaVivaPildoras: View {
    let pildoras: [TarjetaVivaPildora]

    var body: some View {
        // Las etiquetas pasan a la línea siguiente si no caben (idiomas largos, texto grande).
        ViewThatFits(in: .horizontal) {
            HStack(spacing: WidgetDS.Spacing.xs) { etiquetas }
            VStack(alignment: .leading, spacing: WidgetDS.Spacing.xs) { etiquetas }
        }
    }

    @ViewBuilder
    private var etiquetas: some View {
        ForEach(Array(pildoras.enumerated()), id: \.offset) { _, pildora in
            Text(pildora.texto)
                .font(WidgetDS.Typography.labelSmall)
                .lineLimit(1)
                .padding(.horizontal, WidgetDS.Spacing.sm)
                .padding(.vertical, WidgetDS.Spacing.xxs)
                .background(fondo(pildora.tono), in: Capsule())
        }
    }

    private func fondo(_ tono: TarjetaVivaTono?) -> Color {
        guard let tono else { return WidgetColors.track }
        return TarjetaVivaColor.tono(tono).opacity(WidgetDS.Card.fillShade)
    }
}

/// La barra del presupuesto. Se llena al abrirse porque la app la abre vacía y la actualiza al momento: iOS anima el
/// cambio, y con «Reducir movimiento» la app la abre ya llena.
struct TarjetaVivaBarra: View {
    let progreso: Double
    let color: Color

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(WidgetColors.track)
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

    var body: some View {
        HStack(spacing: WidgetDS.Spacing.sm) {
            ForEach(Array(botones.enumerated()), id: \.offset) { _, boton in
                TarjetaVivaBotonVista(boton: boton, referencia: referencia)
            }
        }
    }
}

struct TarjetaVivaBotonVista: View {
    let boton: TarjetaVivaBoton
    let referencia: String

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
            .foregroundStyle(boton.principal ? Color.white : Color.primary)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(boton.principal ? WidgetColors.indigoFill : WidgetColors.track,
                        in: RoundedRectangle(cornerRadius: WidgetDS.Radius.md))
    }
}

// MARK: - Isla

enum TarjetaVivaIsla {
    static func isla(estado: TarjetaVivaEstado, referencia: String, pasada: Bool) -> DynamicIsland {
        DynamicIsland {
            DynamicIslandExpandedRegion(.leading) {
                Image(systemName: estado.icono)
                    .foregroundStyle(TarjetaVivaColor.tonoEnIsla(estado.tono))
                    .font(WidgetDS.Typography.title3)
                    .accessibilityHidden(true)
            }
            DynamicIslandExpandedRegion(.trailing) {
                derecha(estado)
                    .font(WidgetDS.Typography.headline.monospacedDigit())
            }
            DynamicIslandExpandedRegion(.center) {
                Text(estado.titulo)
                    .font(WidgetDS.Typography.subheadlineEmphasized)
                    .lineLimit(1)
            }
            DynamicIslandExpandedRegion(.bottom) {
                VStack(alignment: .leading, spacing: WidgetDS.Spacing.sm) {
                    if !estado.detalle.isEmpty {
                        Text(estado.detalle)
                            .font(WidgetDS.Typography.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                    if let progreso = estado.progreso, let tramo = estado.tramo {
                        TarjetaVivaBarra(progreso: progreso, color: TarjetaVivaColor.tramo(tramo))
                    }
                    if !pasada, !estado.botones.isEmpty {
                        TarjetaVivaBotones(botones: estado.botones, referencia: referencia)
                    }
                }
            }
        } compactLeading: {
            Image(systemName: estado.icono)
                .foregroundStyle(TarjetaVivaColor.tonoEnIsla(estado.tono))
                .accessibilityHidden(true)
        } compactTrailing: {
            derecha(estado)
                .font(WidgetDS.Typography.labelSmall.monospacedDigit())
                .frame(maxWidth: 64)
        } minimal: {
            if TarjetaVivaIsla.hecho(estado) {
                Image(systemName: "checkmark")
                    .foregroundStyle(WidgetColors.success)
            } else {
                Image(systemName: estado.icono)
                    .foregroundStyle(TarjetaVivaColor.tonoEnIsla(estado.tono))
            }
        }
        .widgetURL(estado.enlace.flatMap(URL.init(string:)))
        .keylineTint(TarjetaVivaColor.tonoEnIsla(estado.tono))
    }

    /// «✓» solo para lo que salió bien (verde = hecho). Un final que no lo es —la voz que no entendió, un «Deshacer»—
    /// termina la tarjeta, pero no lleva la marca de hecho.
    static func hecho(_ estado: TarjetaVivaEstado) -> Bool {
        estado.terminado && estado.tono == .hecho
    }

    /// Lo de la derecha: el reloj de la voz mientras corre, «✓» al terminar, o la cifra corta (el % en su color).
    @ViewBuilder
    static func derecha(_ estado: TarjetaVivaEstado) -> some View {
        if !estado.terminado, estado.relojDesde != nil || estado.relojPausado != nil {
            TarjetaVivaReloj(estado: estado)
        } else if hecho(estado) {
            Text(estado.compacto.isEmpty ? "✓" : estado.compacto)
                .foregroundStyle(WidgetColors.success)
        } else {
            Text(estado.compacto)
                .foregroundStyle(estado.tramo.map(TarjetaVivaColor.tramo) ?? .white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }
}
