//
//  CompartidoPersonaNueva.swift
//  Yala
//
//  Compartido estándar (encargo del 29-nov-2026): «Escribir un nombre» desde el botón «Compartido» de un registro. Da de
//  alta a la persona con el mismo camino que ya usan el gasto de Compartido y sus recibos (`CompartidoPersonaAlta.crear`,
//  server-first) y devuelve la persona o el texto del error de siempre (`GroupActionErrorLogic`). Quien llama sigue con
//  ella como si la hubiera elegido.
//

import SwiftData
import SwiftUI

@MainActor
enum CompartidoPersonaNueva {

    enum Resultado {
        case creada(SplitGroup)
        case error(String)
    }

    static func crear(nombre: String, moneda: String, contexto: ModelContext) async -> Resultado {
        do {
            let persona = try await CompartidoPersonaAlta.crear(nombre: nombre, moneda: moneda, contexto: contexto)
            DS.Haptic.success()
            return .creada(persona)
        } catch {
            #if DEBUG
            print("CompartidoPersonaNueva: Error creating person: \(error)")
            #endif
            DS.Haptic.error()
            return .error(GroupActionErrorLogic.message(for: error))
        }
    }
}
