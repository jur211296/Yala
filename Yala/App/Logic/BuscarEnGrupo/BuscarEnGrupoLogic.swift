//
//  BuscarEnGrupoLogic.swift
//  Yala
//
//  Buscar dentro de un grupo (lote P09, card YAL-13): el campo que asoma arriba de los gastos del grupo busca en lo que
//  ya está en el teléfono, sin red, por la descripción, la nota, la categoría, por quién pagó y por el importe. Es la misma
//  regla que Yala web (`buscarGastos` y `buscarPagos`): «120» o «luz» encuentran lo mismo en los dos.
//
//  El importe se lee igual que en Registros (`RecordsListSearchLogic.amount`): «45.90», «45,90», «1.234,50», «1,234.50»,
//  «S/ 1234.5»; sin decimales («45»), todo lo que tenga esa parte entera. Se compara con el importe que enseña la fila,
//  en su divisa.
//

import Foundation

nonisolated enum BuscarEnGrupoLogic {

    /// Lo que entra en la búsqueda de una fila del grupo, ya leído: sin SwiftData, para probar la regla suelta.
    struct Campos: Equatable {
        /// Descripción del gasto. En una liquidación o un saldo inicial, su rótulo.
        var descripcion: String
        /// Quién pagó y, en una liquidación o un saldo inicial, también quién recibe.
        var nombres: [String]
        var importe: Double
        /// La nota y la categoría, si las tiene.
        var otros: [String] = []
    }

    static func consulta(_ texto: String) -> RecordsListSearchLogic.Query {
        RecordsListSearchLogic.query(texto)
    }

    /// Casa por el importe o si cada palabra está en alguno de los textos («cena carla»), sin distinguir mayúsculas ni tildes.
    static func casa(_ campos: Campos, con consulta: RecordsListSearchLogic.Query) -> Bool {
        guard !consulta.isEmpty else { return true }
        if let importe = consulta.amount, importe.matches(campos.importe) { return true }
        let textos = [campos.descripcion] + campos.nombres + campos.otros
        return consulta.text.split(whereSeparator: \.isWhitespace).allSatisfy { palabra in
            textos.contains { $0.localizedStandardContains(palabra) }
        }
    }

    /// Filtra una lista de lo que sea con sus campos. Sin texto, la devuelve tal cual.
    static func filtrar<T>(_ items: [T], texto: String, campos: (T) -> Campos) -> [T] {
        let consulta = consulta(texto)
        guard !consulta.isEmpty else { return items }
        return items.filter { casa(campos($0), con: consulta) }
    }

    // MARK: - Asomar al tirar

    /// Cuánto hay que tirar de la lista, pasado su borde de arriba, para que asome el campo.
    static let distanciaParaAsomar: CGFloat = 44

    /// `sobretiro`: lo que el contenido baja por debajo de su reposo (positivo al tirar hacia abajo).
    static func asoma(sobretiro: CGFloat) -> Bool { sobretiro >= distanciaParaAsomar }

    /// Con VoiceOver no hay gesto de tirar: el campo está siempre a la vista. Con texto, también.
    static func seVe(asomado: Bool, hayTexto: Bool, voiceOver: Bool) -> Bool {
        asomado || hayTexto || voiceOver
    }
}
