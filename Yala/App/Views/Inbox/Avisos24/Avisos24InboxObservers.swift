//
//  Avisos24InboxObservers.swift
//  Yala
//
//  Lo que la Bandeja escucha de sus avisos (2.4): al abrirse recoge lo que iOS entregó, se repinta cuando el archivo
//  cambia y abre el borrador que pidió el toque de un aviso. Aparte del `body` de la Bandeja: el CI (Xcode 26.6) no
//  tipa más de tres modificadores por cadena.
//

import SwiftUI

struct Avisos24InboxObservers: ViewModifier {
    let modelo: Avisos24BandejaModelo
    let onRequestedDraft: () -> Void

    func body(content: Content) -> some View {
        content
            .task { await modelo.recogerYCargar() }
            .onReceive(NotificationCenter.default.publisher(for: AvisosGuardados24Almacen.cambiaron)) { _ in modelo.cargar() }
            .onChange(of: Avisos24AperturaBorrador.shared.pendiente) { _, _ in onRequestedDraft() }
    }
}
