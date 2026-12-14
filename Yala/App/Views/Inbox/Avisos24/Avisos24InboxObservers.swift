//
//  Avisos24InboxObservers.swift
//  Yala
//
//  Lo que la Bandeja escucha de sus avisos (2.4): al abrirse recoge lo que iOS entregó, se repinta cuando el archivo
//  cambia, abre el borrador que pidió el toque de un aviso y elige el chip que pidió el toque de una notificación (chip
//  Avisos, 14-dic-2026). Aparte del `body` de la Bandeja y en dos piezas: el CI (Xcode 26.6) no tipa más de tres
//  modificadores por cadena.
//

import SwiftUI

struct Avisos24InboxObservers: ViewModifier {
    let modelo: Avisos24BandejaModelo
    let onRequestedDraft: () -> Void
    let onRequestedChip: () -> Void

    func body(content: Content) -> some View {
        content
            .modifier(Avisos24PeticionesObservers(onRequestedDraft: onRequestedDraft, onRequestedChip: onRequestedChip))
            .task { await modelo.recogerYCargar() }
            .onReceive(NotificationCenter.default.publisher(for: AvisosGuardados24Almacen.cambiaron)) { _ in modelo.cargar() }
    }
}

/// Las dos peticiones que llegan del toque de una notificación: abrir un borrador y elegir un chip.
private struct Avisos24PeticionesObservers: ViewModifier {
    let onRequestedDraft: () -> Void
    let onRequestedChip: () -> Void

    func body(content: Content) -> some View {
        content
            .onChange(of: Avisos24AperturaBorrador.shared.pendiente) { _, _ in onRequestedDraft() }
            .onReceive(NotificationCenter.default.publisher(for: Avisos24ChipPedido.llego)) { _ in onRequestedChip() }
    }
}
