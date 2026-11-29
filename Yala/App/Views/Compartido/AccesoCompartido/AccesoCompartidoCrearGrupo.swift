//
//  AccesoCompartidoCrearGrupo.swift
//  Yala
//
//  «Crear grupo» de la hoja del botón «Compartido» (decisión de Jürgen del 29-nov-2026, opción A): se cierra el
//  formulario donde se tocó y Compartido abre crear grupo por su camino de siempre (cuenta y consentimiento si faltan); al
//  crearlo, el gasto del grupo nuevo, vacío (`SceneNavigation.navigateToGroupsAndCreateGroupForExpense`, el mismo de
//  «Para dividir un gasto, primero crea un grupo»). Lo de la Bandeja, Foto y Voz sigue en la Bandeja; lo escrito en Nuevo
//  registro no viaja.
//

import SwiftUI

@MainActor
enum AccesoCompartidoCrearGrupo {

    /// Lo que tarda UIKit en terminar de cerrar una hoja (~0,3-0,5 s, `swiftui-ds.md`): pedir la de crear grupo antes, con
    /// la del formulario aún bajando, la deja sin presentar.
    static let esperaTrasCerrar: Duration = .milliseconds(650)

    /// Cierra el formulario y, ya cerrado, pide crear el grupo en Compartido. Sin la navegación de la ventana (una
    /// pantalla presentada fuera de ella), solo cierra.
    static func pedir(navigation: SceneNavigation?, cerrando cerrar: () -> Void) {
        cerrar()
        guard let navigation else { return }
        Task { @MainActor in
            do { try await Task.sleep(for: esperaTrasCerrar) } catch { return }
            navigation.navigateToGroupsAndCreateGroupForExpense()
        }
    }
}
