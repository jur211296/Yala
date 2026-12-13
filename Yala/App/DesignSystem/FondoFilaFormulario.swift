//
//  FondoFilaFormulario.swift
//  Yala
//
//  El fondo de las filas de un `Form` es la tarjeta de Yala, no el gris de iOS (opción A de Jürgen, 12-dic-2026,
//  card YAL-404). Un `Form` con `.scrollContentBackground(.hidden)` oculta el fondo de la lista pero deja el fondo de
//  fila del sistema, que en una hoja oscura es el gris «elevado» (#2C2C2E). Con esta pieza cada fila pinta
//  `theme.card`, igual que `YalaSettingsSection` y la tarjeta sólida de Pagos planificados y Cuenta: #1C1C1F en
//  Oscuro, #10101B en Liquid Glass y blanco en Claro.
//
//  Uso: en un `Form` con campos, `YalaFormSection` en vez de `Section`, con las mismas formas de escribirla:
//
//      Form {
//          YalaFormSection(L10n.algo) { TextField(…) }
//          YalaFormSection { Toggle(…) } footer: { Text(…) }
//      }
//
//  Los controles de iOS dentro de la fila (segmentado, fecha, − +, interruptor) conservan su gris propio.
//  Lo fija `YalaTests/FondoCamposFormularios/`: todo `Form` de `Yala/App/Views` con campos usa esta pieza.
//

import SwiftUI

// MARK: - Modificador

private struct YalaFondoFilaModifier: ViewModifier {
    @Environment(\.yalaTheme) private var theme

    func body(content: Content) -> some View {
        // Color sólido de la tarjeta, sin material: es contenido que se desplaza (regla de controles sin vidrio) y
        // es lo que pinta la tarjeta de Yala en Liquid Glass (#10101B medido).
        content.listRowBackground(theme.card)
    }
}

extension View {
    /// Fondo de fila de un `Form` igual a la tarjeta de Yala. Se aplica a las filas de una sección.
    func yalaFondoFila() -> some View {
        modifier(YalaFondoFilaModifier())
    }
}

// MARK: - Sección

/// `Section` de un `Form` cuyas filas pintan la tarjeta de Yala.
struct YalaFormSection<Content: View, Header: View, Footer: View>: View {
    private let content: Content
    private let header: Header
    private let footer: Footer

    init(
        @ViewBuilder content: () -> Content,
        @ViewBuilder header: () -> Header,
        @ViewBuilder footer: () -> Footer
    ) {
        self.content = content()
        self.header = header()
        self.footer = footer()
    }

    var body: some View {
        Section {
            content.yalaFondoFila()
        } header: {
            header
        } footer: {
            footer
        }
    }
}

extension YalaFormSection where Header == EmptyView, Footer == EmptyView {
    init(@ViewBuilder content: () -> Content) {
        self.init(content: content, header: { EmptyView() }, footer: { EmptyView() })
    }
}

extension YalaFormSection where Header == EmptyView {
    init(@ViewBuilder content: () -> Content, @ViewBuilder footer: () -> Footer) {
        self.init(content: content, header: { EmptyView() }, footer: footer)
    }
}

extension YalaFormSection where Footer == EmptyView {
    init(@ViewBuilder content: () -> Content, @ViewBuilder header: () -> Header) {
        self.init(content: content, header: header, footer: { EmptyView() })
    }
}

extension YalaFormSection where Header == Text, Footer == EmptyView {
    /// Igual que `Section("título") { … }` con un `String` ya localizado.
    init<S: StringProtocol>(_ title: S, @ViewBuilder content: () -> Content) {
        self.init(content: content, header: { Text(title) }, footer: { EmptyView() })
    }
}
