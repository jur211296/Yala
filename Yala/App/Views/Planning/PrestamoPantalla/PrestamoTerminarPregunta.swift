//
//  PrestamoTerminarPregunta.swift
//  Yala
//
//  La pregunta de «Terminar el préstamo» (YAL-394) y su aviso de error. Una `.alert` y no un `confirmationDialog`:
//  colgado de un botón, en iOS 26 el diálogo no pinta «Cancelar» (regla de `swiftui-ds.md`), y aquí la salida de no
//  hacer nada tiene que verse porque registra un gasto. Fuera del `body` del detalle, para que el compilador lo tipe
//  por partes (regla del CI con Xcode 26.6). Los textos de los botones van literales: un label que depende del estado
//  en el `actions` de una alerta rompía la app.
//

import SwiftUI

/// Lo que se pregunta al tocar «Terminar el préstamo»: las cifras se copian al abrir la pregunta.
struct PrestamoTerminarPregunta: Identifiable {
    let capitalText: String
    /// El interés que ya no se paga, o `nil` si el préstamo no tiene interés.
    let interestText: String?
    var id: String { capitalText }
}

struct PrestamoTerminarAlerts: ViewModifier {
    @Binding var isAsking: Bool
    let question: PrestamoTerminarPregunta?
    @Binding var showsError: Bool
    let onConfirm: () -> Void

    func body(content: Content) -> some View {
        content
            .alert(L10n.PrestamoPantalla.finishAlertTitle, isPresented: $isAsking, presenting: question) { _ in
                Button(L10n.PrestamoPantalla.finishConfirm, role: .destructive) { onConfirm() }
                    .accessibilityIdentifier("prestamo_pantalla_finish_confirm")
                Button(L10n.Action.cancel, role: .cancel) {}
            } message: { asked in
                if let interest = asked.interestText {
                    Text(L10n.PrestamoPantalla.finishAlertMessage(asked.capitalText, interest))
                } else {
                    Text(L10n.PrestamoPantalla.finishAlertMessageNoInterest(asked.capitalText))
                }
            }
            .alert(L10n.PrestamoPantalla.finishError, isPresented: $showsError) {
                Button(L10n.Common.ok) {}
            }
    }
}
