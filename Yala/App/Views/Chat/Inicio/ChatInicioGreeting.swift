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
//  icono; antes eran tres botones grandes de color (variante 3 de L14-4). El saludo lleva el avatar de Yala IA, que
//  saluda una vez al abrir el chat y se queda en reposo.
//

import SwiftUI

struct ChatInicioGreeting: View {

    /// Las opciones que salen, en orden. La prueba de cortesía de Primeros pasos no lleva «Crea conversando».
    let branches: [ChatInicioBranch]
    let onSelect: (ChatInicioBranch) -> Void

    /// «Al abrir el chat saluda una vez»: el gesto de bienvenida dura un ciclo y luego queda en reposo, quieta.
    @State private var saludoTerminado = false

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            HStack {
                ChatYalaIARow(estado: saludoTerminado ? .reposo : .bienvenida, animada: !saludoTerminado) {
                    // Con «Crea conversando» son tres cosas; sin ella (prueba de cortesía), el saludo de las dos de siempre.
                    Text(branches.contains(.create) ? L10n.IAGuiados.greeting : L10n.UXL14.greetingTwoUses)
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
            .alineadoConBurbujaDeYalaIA()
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
