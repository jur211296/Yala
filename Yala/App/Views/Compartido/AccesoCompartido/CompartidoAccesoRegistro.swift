//
//  CompartidoAccesoRegistro.swift
//  Yala
//
//  Compartido estándar (encargo del 29-nov-2026): lo que cuelga de Nuevo registro y Editar gasto para el botón
//  «Compartido»: la hoja «Grupo | Persona» y, en un registro nuevo, el formulario compartido con lo escrito. Van en un
//  modificador propio para no sumar eslabones a la cadena del `body` del formulario (el presupuesto del type-checker del
//  CI, `swiftui-ds.md`: como mucho tres por modificador).
//

import SwiftUI

struct CompartidoAccesoRegistro: ViewModifier {
    @Binding var showsSheet: Bool
    @Binding var newRecordRequest: NuevoRegistroACompartidoRequest?
    let groups: [SplitGroup]
    let onCreateGroup: () -> Void
    let onPick: (SplitGroup) -> Void
    let onNewRecordFinished: (SplitGroup?) -> Void

    func body(content: Content) -> some View {
        content
            .compartidoHoja(isPresented: $showsSheet, groups: groups, onCreateGroup: onCreateGroup, onPick: onPick)
            .nuevoRegistroACompartidoFlow($newRecordRequest, onFinished: onNewRecordFinished)
    }
}
