//
//  TurnoDelAviso.swift
//  Yala
//
//  Robustez de avisos y correo (29-nov-2026): el aviso con «Deshacer» (`DraftDiscardUndoNotice`) se cierra solo a sí
//  mismo. Cada aviso que sale abre un turno; el botón, ⌘Z y su temporizador cierran con el turno que les tocó, y si
//  mientras tanto salió otro aviso, ese otro se queda.
//
//  Lo que pasaba: el botón corría su acción y después cerraba «el aviso», el que hubiera. Si la acción pedía un aviso
//  nuevo («Apuntaste … · Deshacer» → «Eliminaste … · Deshacer»), el cierre se llevaba ese nuevo y la persona perdía su
//  segundo «Deshacer». El detalle de pagos lo esquivaba pidiendo el aviso una vuelta del main actor después.
//

import Foundation

nonisolated struct TurnoDelAviso: Equatable, Sendable {

    /// El turno del aviso que salió el último. 0: todavía no salió ninguno.
    private(set) var actual = 0

    /// Sale un aviso: su turno es el siguiente.
    mutating func abrir() -> Int {
        actual += 1
        return actual
    }

    /// ¿Puede quien tiene `turno` cerrar el aviso? Solo si sigue siendo el último que salió.
    func puedeCerrar(_ turno: Int) -> Bool {
        turno == actual
    }
}
