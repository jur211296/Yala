//
//  DSDeLaExtension.swift
//  YalaNotificacionAprobar
//
//  Los tokens del sistema de diseño que usa la vista ampliada (`Avisos24AprobarVista`). `DesignTokens.swift` no entra
//  en la extensión: arrastra el tema entero. Cada línea es copia literal de la suya en `DesignTokens.swift`, y
//  `Avisos24AprobarTokensTests` lo comprueba: si un token cambia allí, la prueba pide cambiarlo aquí.
//

import SwiftUI

enum DS {
    enum Spacing {
        static let xxs: CGFloat = 2
        static let xs: CGFloat = 4
        static let sm: CGFloat = 8
        static let md: CGFloat = 12
        static let lg: CGFloat = 16
    }

    enum Animation {
        static let fast: Double = 0.15
    }

    enum Typography {
        static let body = Font.body
        static let subheadline = Font.subheadline
        static let subheadlineEmphasized = Font.subheadline.weight(.semibold)
        static let label = Font.subheadline.weight(.medium)
        static let labelSmall = Font.caption.weight(.medium)
        static let amountLarge = Font.system(.title, design: .rounded).weight(.bold)
    }

    enum Semantic {
        static let successBackground = Color.green.opacity(0.15)
        static let warningBackground = Color.orange.opacity(0.15)
        static let successForeground = Color.green
        static let warningForeground = Color.orange
    }
}
