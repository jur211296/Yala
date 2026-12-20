//
//  ChatInicioGreeting.swift
//  Yala
//
//  El chat vacío cuando Yala IA está disponible (encargo del 17-nov, «limpiar el chat lo más posible en cada paso»): el
//  saludo y debajo solo las tres opciones, sin subtextos ni listas. Lo que antes iba dentro de cada ficha (el ejemplo de
//  apuntar, las tres preguntas, los atajos de crear) sale ahora como respuesta de Yala al tocar una (`ChatInicioOptionsView`).
//
//  Desde la mascota (punto 9, opción A de Jürgen, 14-dic-2026; card YAL-448) las opciones son píldoras chicas bajo el
//  saludo, del mismo gris que el resto de controles del contenido (`contentControlFill`), con el color solo en el
//  icono; antes eran tres botones grandes de color (variante 3 de L14-4).
//
//  Desde la pieza 3 de la revisión profunda (opción 5C, card YAL-622), con la mascota encendida, Yala IA se presenta
//  grande al abrir el chat vacío: la Gota de 96 pt arriba, centrada, saluda una vez y se queda quieta, y debajo dice
//  «Hola, soy Yala IA. Puedo ayudarte con esto:» con la cara chica, sobre las opciones (como Fable, Speak o Brainly).
//  Con texto de accesibilidad la Gota grande no sale y el texto se queda con el sitio. Con la mascota apagada, el saludo
//  de siempre, sin Gota.
//

import SwiftUI

struct ChatInicioGreeting: View {

    /// Las opciones que salen, en orden. La prueba de cortesía de Primeros pasos no lleva «Crea conversando».
    let branches: [ChatInicioBranch]
    let onSelect: (ChatInicioBranch) -> Void

    /// «Al abrir el chat saluda una vez»: el gesto de bienvenida dura un ciclo y luego queda en reposo, quieta.
    @State private var saludoTerminado = false

    @Environment(\.chatMuestraAvatarYalaIA) private var muestraAvatar
    @Environment(\.dynamicTypeSize) private var tipoDeLetra
    @Environment(\.yalaTheme) private var theme

    var body: some View {
        let ladoGrande = muestraAvatar ? ChatPresentacionLogic.ladoGrande(tipoDeLetra: tipoDeLetra) : nil
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            if let lado = ladoGrande {
                // Una sola Gota se mueve: la grande saluda; la chica del saludo, quieta.
                MascotaGota(estado: saludoTerminado ? .reposo : .bienvenida, lado: lado,
                            paleta: MascotaPaleta(tema: theme), animada: !saludoTerminado)
                    .mascotaContexto(.bienvenida)
                    .frame(maxWidth: .infinity)
                    .padding(.top, DS.Spacing.sm)
                    .padding(.bottom, DS.Spacing.xs)
                    .accessibilityIdentifier("chat_yala_ia_presentacion")
            }
            HStack {
                // Sin la grande (texto de accesibilidad), saluda la chica, como antes.
                ChatYalaIARow(estado: ladoGrande != nil || saludoTerminado ? .reposo : .bienvenida,
                              animada: ladoGrande == nil && !saludoTerminado, lado: MascotaLado.chico) {
                    Text(ChatPresentacionLogic.saludo(conMascota: muestraAvatar, conCrear: branches.contains(.create)))
                        .font(DS.Typography.body)
                        .foregroundStyle(.thPrimaryText)
                        .padding(.horizontal, DS.Spacing.lg)
                        .padding(.vertical, DS.Spacing.md)
                        .background(.thCard)
                        .clipShape(ChatBubbleShape())
                }
                Spacer(minLength: DS.Spacing.xxxl)
            }

            FlowLayout(spacing: DS.Spacing.sm) {
                ForEach(branches, id: \.self) { branch in
                    startPill(branch)
                }
            }
            .alineadoConBurbujaDeYalaIA(lado: MascotaLado.chico)
        }
        .task { await terminarSaludo() }
    }

    private func terminarSaludo() async {
        guard !saludoTerminado else { return }
        do {
            try await Task.sleep(for: .seconds(MascotaPose.ciclo))
        } catch {
            return // El chat se cerró antes: no hay nada que dejar quieto.
        }
        saludoTerminado = true
    }

    private func startPill(_ branch: ChatInicioBranch) -> some View {
        Button {
            onSelect(branch)
        } label: {
            // La letra y el aire de los chips del chat (los de las tarjetas de borrador): «píldoras chicas».
            HStack(spacing: DS.Spacing.xs) {
                Image(systemName: Self.icon(branch))
                    .font(DS.Typography.labelSmall.weight(.semibold))
                    .foregroundStyle(Self.iconColor(branch))
                Text(Self.title(branch))
                    .font(DS.Typography.labelSmall)
                    .foregroundStyle(.thPrimaryText)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, DS.Chip.paddingH)
            .padding(.vertical, DS.Chip.paddingV)
            .contentControlFill(Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .modifier(CourtesyAnchor(isLogExpense: branch == .logExpense))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier(Self.identifier(branch))
    }

    static func title(_ branch: ChatInicioBranch) -> String {
        switch branch {
        case .logExpense: L10n.UXL14.logTitle
        case .askFinances: L10n.UXL14.askTitle
        case .create: L10n.IAGuiados.greetingCreateTitle
        }
    }

    static func icon(_ branch: ChatInicioBranch) -> String {
        switch branch {
        case .logExpense: "square.and.pencil"
        case .askFinances: "questionmark"
        case .create: "sparkles"
        }
    }

    /// El color de cada opción, solo en su icono (en la píldora gris). Los mismos matices de los botones de antes; el
    /// turquesa en su versión adaptativa, que se lee también sobre la superficie oscura.
    static func iconColor(_ branch: ChatInicioBranch) -> Color {
        switch branch {
        case .logExpense: .emphasisPinkFill
        case .askFinances: .electricIndigo
        case .create: .incomeAmount
        }
    }

    /// `chat_log_expense` es el de la ficha de antes: lo leen la guía de foco de la prueba y los XCUITest.
    static func identifier(_ branch: ChatInicioBranch) -> String {
        switch branch {
        case .logExpense: "chat_log_expense"
        case .askFinances: "chat_start_ask"
        case .create: "chat_start_create"
        }
    }
}

/// Las reglas puras de la presentación del chat (5C), para probarlas sin pantalla.
enum ChatPresentacionLogic {
    /// El lado de la Gota que se presenta: la grande (96 pt). Es el vacío de pantalla completa del chat, así que va con
    /// el contexto de bienvenida (sin el tope de 64). Con un tamaño de accesibilidad no sale: el texto manda.
    static func ladoGrande(tipoDeLetra: DynamicTypeSize) -> CGFloat? {
        tipoDeLetra.isAccessibilitySize ? nil : MascotaLado.grande
    }

    /// El saludo: con la mascota, se presenta («Hola, soy Yala IA…»); sin ella, el de siempre. Con «Crea conversando»
    /// son tres cosas; sin ella (prueba de cortesía), el de las dos de siempre.
    @MainActor
    static func saludo(conMascota: Bool, conCrear: Bool) -> String {
        if conMascota { return MascotaChatText.presentacion }
        return conCrear ? L10n.IAGuiados.greeting : L10n.UXL14.greetingTwoUses
    }
}

/// La guía de foco de la prueba de Yala IA de Primeros pasos (Y23-09) señala «Apunta un gasto».
private struct CourtesyAnchor: ViewModifier {
    let isLogExpense: Bool

    func body(content: Content) -> some View {
        if isLogExpense {
            content.coachMarkAnchor(ChatCourtesyTrial.logExpenseAnchor)
        } else {
            content
        }
    }
}
