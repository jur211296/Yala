//
//  ChatMessageBubble.swift
//  Yala
//
//  Burbuja de un mensaje del chat, como en una app de mensajería: el color dice quién habla (la del usuario en el
//  acento, a la derecha; la de Yala IA en blanco, a la izquierda). Los de Yala IA llevan a su izquierda el avatar de la
//  mascota (punto 9 de la mascota, card YAL-448) cuando el chat lo pide (`chatMuestraAvatarYalaIA`): lo pide el chat de
//  Yala IA, no el de Grupos ni la vista previa de la bienvenida. Desde la pieza 3 de la revisión profunda (opción 5C,
//  card YAL-622) cada respuesta firma con la cara de 40 pt y el nombre «Yala IA» encima, como Scout en Fable.
//

import SwiftUI

struct ChatMessageBubble: View {

    let message: ChatMessage
    var viewModel: ChatAssistantViewModel?

    @Environment(\.yalaTheme) private var theme
    @Environment(\.chatMuestraAvatarYalaIA) private var muestraAvatar
    @Environment(\.dynamicTypeSize) private var tipoDeLetra

    private var isUser: Bool { message.role == .user }

    /// Los adjuntos que van dentro de la columna de la burbuja; el guiado va aparte, a todo lo ancho.
    private var columnAttachments: [ChatAttachment] {
        (message.attachments ?? []).filter { if case .guided = $0 { false } else { true } }
    }

    private var guidedState: ChatGuidedFlowState? {
        for attachment in message.attachments ?? [] {
            if case .guided(let state) = attachment { return state }
        }
        return nil
    }

    /// Con la Gota a la vista, la frase de entrada del guiado va dentro del globo de su primera pregunta: una Gota, no la
    /// firma y otra más. Cancelado, o sin la Gota, la burbuja de siempre.
    private var guidedSpeaksInItsBubble: Bool {
        guard let guidedState, viewModel != nil, columnAttachments.isEmpty else { return false }
        return guidedState.status != .cancelled
            && MascotaPreguntaLogic.seVe(muestraMascota: muestraAvatar, tipoDeLetra: tipoDeLetra)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            if !guidedSpeaksInItsBubble {
                HStack {
                    if isUser { Spacer(minLength: DS.Spacing.xxxl) }

                    ChatYalaIARow(isUser: isUser, conNombre: true) {
                        VStack(alignment: isUser ? .trailing : .leading, spacing: DS.Spacing.sm) {
                            bubbleText
                                .padding(.horizontal, DS.Spacing.lg)
                                .padding(.vertical, DS.Spacing.md)
                                .background(isUser ? AnyShapeStyle(theme.accent) : AnyShapeStyle(.thCard))
                                .clipShape(ChatBubbleShape())

                            if !columnAttachments.isEmpty, let viewModel {
                                ChatAttachmentsView(
                                    messageID: message.id,
                                    attachments: columnAttachments,
                                    viewModel: viewModel
                                )
                            }
                        }
                    }

                    if !isUser { Spacer(minLength: DS.Spacing.xxxl) }
                }
            }

            // El guiado ocupa el ancho del hilo, como las pantallas de Primeros pasos.
            if let guidedState, let viewModel {
                ChatGuidedFlowCard(messageID: message.id, state: guidedState, viewModel: viewModel,
                                   intro: guidedSpeaksInItsBubble ? ChatBubbleText.paragraphs(of: message.text) : [])
            }
        }
    }

    /// El texto, en párrafos separados. La negrita y el `código` llegan del markdown en línea de la respuesta; las
    /// cifras van con dígitos de ancho fijo para que un importe se lea de un vistazo. Un enlace solo se puede tocar si
    /// es de Yala (`YalaIAAnswerLinkPolicy`); los demás salen como texto.
    private var bubbleText: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            ForEach(Array(ChatBubbleText.paragraphs(of: message.text).enumerated()), id: \.offset) { _, paragraph in
                TextoConMontos(YalaIAAnswerLinkPolicy.inlineMarkdown(paragraph))
            }
        }
        .font(DS.Typography.body.monospacedDigit())
        .foregroundStyle(isUser ? AnyShapeStyle(theme.onAccent) : AnyShapeStyle(.thPrimaryText))
    }
}

// MARK: - Avatar de Yala IA (mascota, punto 9)

extension EnvironmentValues {
    /// `true` en el chat de Yala IA con la mascota encendida (`AppPreferences.muestraMascota(en: .ia)`): sus mensajes
    /// llevan el avatar. Por defecto `false`: el chat de Grupos y la vista previa de la bienvenida siguen como estaban.
    @Entry var chatMuestraAvatarYalaIA: Bool = false
}

/// El avatar de Yala IA: la Gota del color del tema, de 40 pt junto a sus respuestas (5C) y de 28 junto al saludo.
/// Para VoiceOver es decoración (lo dice `MascotaGota`).
struct ChatYalaIAAvatar: View {
    var estado: MascotaEstado = .reposo
    var animada: Bool = false
    var lado: CGFloat = ChatYalaIALayout.ladoFirma
    @Environment(\.yalaTheme) private var theme

    var body: some View {
        MascotaGota(estado: estado, lado: lado, paleta: MascotaPaleta(tema: theme), animada: animada)
    }
}

/// Lo que dice Yala IA con su avatar a la izquierda, como la foto de un contacto. Sin avatar (mascota apagada, mensaje
/// de la persona o un chat que no lo pide) pinta el contenido solo, como antes. Con texto de accesibilidad el avatar va
/// encima y la burbuja baja a su línea, con todo el ancho; si el avatar no cabe, `MascotaGota` se esconde sola.
struct ChatYalaIARow<Content: View>: View {
    var isUser: Bool = false
    var estado: MascotaEstado = .reposo
    var animada: Bool = false
    /// El lado de la cara: 40 pt junto a lo que responde (5C); el saludo pasa el chico.
    var lado: CGFloat = ChatYalaIALayout.ladoFirma
    /// «Yala IA» encima de lo que dice, como Scout en Fable: lo llevan sus respuestas.
    var conNombre: Bool = false
    @ViewBuilder let content: Content

    @Environment(\.chatMuestraAvatarYalaIA) private var muestraAvatar
    @Environment(\.dynamicTypeSize) private var tipoDeLetra

    var body: some View {
        if muestraAvatar, !isUser {
            let pila = ChatYalaIALayout.apila(tipoDeLetra)
            let layout = pila
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: DS.Spacing.xs))
                : AnyLayout(HStackLayout(alignment: .top, spacing: DS.Spacing.sm))
            layout {
                ChatYalaIAAvatar(estado: estado, animada: animada, lado: lado)
                    // Junto a la burbuja, a la altura de su primera línea; con el nombre encima, a la del nombre.
                    .padding(.top, pila || conNombre ? DS.Spacing.none : DS.Spacing.xs)
                if conNombre {
                    VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                        Text(MascotaText.nombre)
                            .font(DS.Typography.labelSmall.weight(.semibold))
                            .foregroundStyle(.thAccentText)
                            .accessibilityIdentifier("chat_yala_ia_firma")
                        content
                    }
                } else {
                    content
                }
            }
        } else {
            content
        }
    }
}

/// Dónde va el avatar y cuánto se corre lo que cuelga de un mensaje de Yala IA (sus opciones), para alinearse con la
/// burbuja. Lógica pura.
enum ChatYalaIALayout {
    /// La cara que firma cada respuesta (5C): entre la chica (28) y la mediana (56).
    static let ladoFirma: CGFloat = 40

    /// Con un tamaño de accesibilidad el avatar va encima y la burbuja baja a su línea.
    static func apila(_ tipoDeLetra: DynamicTypeSize) -> Bool { tipoDeLetra.isAccessibilitySize }

    /// Lo que se corre a la derecha lo que va bajo una burbuja de Yala IA: el lado del avatar y su separación. Cero sin
    /// avatar o cuando la burbuja baja a su línea.
    static func sangria(muestraAvatar: Bool, tipoDeLetra: DynamicTypeSize, lado base: CGFloat = ladoFirma) -> CGFloat {
        guard muestraAvatar, !apila(tipoDeLetra),
              let lado = MascotaReglas.ladoVisible(base: base, contexto: .uso, tipoDeLetra: tipoDeLetra)
        else { return 0 }
        return lado + DS.Spacing.sm
    }
}

extension View {
    /// Alinea lo que cuelga de un mensaje de Yala IA (las opciones del inicio, las píldoras del saludo) con su burbuja.
    /// `lado` es el de la cara de la burbuja de la que cuelga: 40 bajo una respuesta, el chico bajo el saludo.
    func alineadoConBurbujaDeYalaIA(lado: CGFloat = ChatYalaIALayout.ladoFirma) -> some View {
        modifier(AlineadoConBurbujaDeYalaIA(lado: lado))
    }
}

private struct AlineadoConBurbujaDeYalaIA: ViewModifier {
    let lado: CGFloat
    @Environment(\.chatMuestraAvatarYalaIA) private var muestraAvatar
    @Environment(\.dynamicTypeSize) private var tipoDeLetra

    func body(content: Content) -> some View {
        content.padding(.leading, ChatYalaIALayout.sangria(muestraAvatar: muestraAvatar, tipoDeLetra: tipoDeLetra,
                                                           lado: lado))
    }
}

/// La forma de toda burbuja del chat: radio grande y esquina continua. La comparten el mensaje, el saludo con sus
/// sugerencias y el «pensando», para que el hilo tenga una sola silueta.
struct ChatBubbleShape: Shape {
    func path(in rect: CGRect) -> Path {
        RoundedRectangle(cornerRadius: DS.Radius.xl, style: .continuous).path(in: rect)
    }
}

/// Cómo se parte el texto de una burbuja.
enum ChatBubbleText {
    /// Párrafos: lo que separa una línea en blanco. Los saltos simples se quedan dentro del párrafo, y un texto sin
    /// líneas en blanco es un solo párrafo, tal cual.
    nonisolated static func paragraphs(of text: String) -> [String] {
        let normalized = text.replacingOccurrences(of: "\r\n", with: "\n")
        let blocks = normalized
            .components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        return blocks.isEmpty ? [text] : blocks
    }
}
