//
//  RepartoDeLaUltimaEdicion.swift
//  Yala
//
//  Dos personas editan a la vez el mismo gasto de grupo y quedan partes de más (YAL-748). El servidor resuelve fila a fila:
//  si una añade a alguien y la otra cambia el reparto sin él, el añadido se queda y las partes suman más que el gasto. Lo
//  mismo si una de las dos ediciones viene de una versión que borra las partes y crea otras (la web hasta ese día, y la app
//  de antes de YAL-740).
//
//  Una edición sube entera: el importe del gasto y todas sus partes llevan el mismo instante y el mismo teléfono en su
//  reloj. Al bajarla se sabe cuáles son suyas; las demás son de una edición anterior y sobran. Solo se decide cuando las
//  suyas, por sí solas, suman el gasto: con la edición a medias no se toca nada.
//
//  Unas partes que bajan SIN su gasto no se juzgan, aunque sobren: no se sabe si su edición perdió o si aún está llegando, y
//  borrar una buena es peor que dejar una de más, que se ve y se corrige al editar (revisor con checklist, YAL-748).
//
//  Pura: recibe lo que bajó y lo que hay, no lee SwiftData.
//

import Foundation

nonisolated enum RepartoDeLaUltimaEdicion {

    /// Una parte de un gasto. `reloj` es el de su importe si bajó en esta página, o `nil` si ya estaba en el teléfono.
    struct Parte: Equatable, Sendable {
        let id: UUID
        let importe: Double
        let reloj: String?
    }

    /// Las partes que sobran en un gasto cuyo importe se escribió con `relojDelGasto`.
    static func sobrantes(importe: Double, relojDelGasto: String, partes: [Parte]) -> [UUID] {
        guard let edicion = edicion(relojDelGasto) else { return [] }
        let suyas = partes.filter { $0.reloj.flatMap(Self.edicion) == edicion }
        guard !suyas.isEmpty, suyas.count < partes.count,
              abs(suyas.reduce(0) { $0 + $1.importe } - importe) < tolerancia else { return [] }
        let otras = partes.filter { otra in !suyas.contains { $0.id == otra.id } }
        // Una parte escrita DESPUÉS que el gasto no es de una edición anterior: no se entiende, y no se toca nada.
        guard otras.allSatisfy({ ($0.reloj ?? "") < relojDelGasto }) else { return [] }
        return otras.map(\.id)
    }

    /// La mitad de un céntimo, como comprueba el servidor (`web_update_group_expense`).
    private static let tolerancia = 0.005

    /// El instante y el teléfono de un reloj «<instante>-<contador>-<teléfono>»: el contador cambia dentro de una edición.
    private static func edicion(_ reloj: String) -> String? {
        let piezas = reloj.split(separator: "-", omittingEmptySubsequences: false)
        guard piezas.count >= 3, let telefono = piezas.last, !telefono.isEmpty else { return nil }
        return piezas.dropLast(2).joined(separator: "-") + "|" + telefono
    }
}
