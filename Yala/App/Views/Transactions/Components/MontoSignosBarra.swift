//
//  MontoSignosBarra.swift
//  Yala
//
//  La fila «+ −  = S/ 20.50» sobre el teclado del monto (opción A elegida por Jürgen, 30-dic-2026). El teclado sigue
//  siendo el del iPhone: aquí solo van los dos signos y el resultado.
//

import SwiftUI

struct MontoSignosBarra: View {
    /// La letra más pequeña de una cuenta larga; si ni así cabe, el campo se desplaza con el cursor.
    static let letraMinima: CGFloat = 22

    let estado: MontoConSignosLogic.Estado
    /// Pantalla baja (iPhone SE): la fila no lleva aire propio, para que quepa el chip de la categoría.
    let compacta: Bool
    /// Sin nada escrito no hay a qué sumarle.
    let puedeSumar: Bool
    let formato: (Double) -> String
    let onSigno: (MontoConSignosLogic.Signo) -> Void

    var body: some View {
        HStack(spacing: DS.Spacing.sm) {
            boton(.mas, icono: "plus", nombre: MontoYFavoritoText.sumar, id: "new_transaction_sign_plus")
            boton(.menos, icono: "minus", nombre: MontoYFavoritoText.restar, id: "new_transaction_sign_minus")
            Spacer(minLength: DS.Spacing.sm)
            resultado
        }
        // Con el texto al máximo la barra ya ocupa media pantalla: esta fila crece hasta el primer tamaño de accesibilidad.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private func boton(
        _ signo: MontoConSignosLogic.Signo, icono: String, nombre: String, id: String
    ) -> some View {
        Button { onSigno(signo) } label: {
            Image(systemName: icono)
                .font(DS.Typography.label)
                .foregroundStyle(puedeSumar ? AnyShapeStyle(.primary) : AnyShapeStyle(.tertiary))
                .frame(width: 56, height: 36)
                .background(Capsule().fill(.thCard))
                .padding(.vertical, compacta ? DS.Spacing.none : DS.Spacing.xs)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!puedeSumar)
        .accessibilityLabel(nombre)
        .accessibilityIdentifier(id)
    }

    @ViewBuilder
    private var resultado: some View {
        switch estado {
        case .sinCuenta:
            EmptyView()
        case .resultado(let valor):
            Text(verbatim: "= \(formato(valor))")
                .font(DS.Typography.headline)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .accessibilityLabel(MontoYFavoritoText.resultado(formato(valor)))
                .accessibilityIdentifier("new_transaction_sum_result")
        case .noPositivo:
            aviso(MontoYFavoritoText.noPositivo)
        case .noSeEntiende:
            aviso(MontoYFavoritoText.noSeEntiende)
        }
    }

    private func aviso(_ texto: String) -> some View {
        Text(texto)
            .font(DS.Typography.caption)
            .foregroundStyle(DS.Semantic.warningForeground)
            .multilineTextAlignment(.trailing)
            .lineLimit(2)
            .minimumScaleFactor(0.7)
            .accessibilityIdentifier("new_transaction_sum_problem")
    }
}
