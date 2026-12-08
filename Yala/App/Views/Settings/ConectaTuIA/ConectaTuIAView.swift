//
//  ConectaTuIAView.swift
//  Yala
//
//  «Conecta tu IA» desde 2.4 (Integraciones, parte 2): abre la guía de pasos exactos de un paso por pantalla
//  (`IntegracionGuiaView(.ia)`), que pregunta qué IA usas (Claude, ChatGPT o Grok). Llega desde el detalle de cada IA en
//  Ajustes › Integraciones («Empezar», «Ver los pasos otra vez», «Vuelve a conectar») y, en una hoja, desde la Bandeja
//  vacía. Lo que tenía la pantalla de 2.3 —el estado de cada IA y «Desconectar»— vive en ese detalle (parte 1).
//

import SwiftUI

struct ConectaTuIAView: View {
    enum Presentation {
        /// Empujada en Ajustes.
        case settings
        /// En una hoja (Bandeja): «Salir» cierra la hoja.
        case sheet
    }

    var presentation: Presentation = .settings

    @Environment(\.dismiss) private var dismiss

    init(presentation: Presentation = .settings) {
        self.presentation = presentation
    }

    var body: some View {
        IntegracionGuiaView(.ia, alCerrar: presentation == .sheet ? { dismiss() } : nil)
    }
}
