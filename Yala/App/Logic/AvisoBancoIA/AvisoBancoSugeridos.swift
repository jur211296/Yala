//
//  AvisoBancoSugeridos.swift
//  Yala
//
//  La marca «Sugerido por Yala IA» de la Bandeja (2.3, aviso-banco-push). El modelo del borrador no tiene dónde guardar
//  que la cuenta o la categoría las propuso la IA, y cambiarlo pediría un campo nuevo en CloudKit (fuera del encargo).
//  Se apunta en ESTE teléfono, por el instante de creación del borrador, y la fila la enseña mientras la cuenta o la
//  categoría sigan siendo las propuestas: si la persona las cambia, la marca se va sola.
//
//  Residual aceptado: el borrador que llega a otro aparato por la sincronización no trae la marca.
//

import Foundation

nonisolated enum AvisoBancoSugeridos {

    struct Marca: Codable, Equatable, Sendable {
        /// `shortcutID` de la cuenta que propuso la IA, si propuso cuenta.
        var cuenta: String?
        /// `shortcutID` de la subcategoría que propuso la IA, si propuso categoría.
        var categoria: String?
    }

    static let key = "avisoBanco.sugeridosIA"
    /// Los últimos 200: un borrador más viejo ya se aprobó o se descartó.
    static let limite = 200

    /// La clave de un borrador: su instante de creación en milisegundos (es el mismo al leerlo después).
    static func clave(createdAt: Date) -> String {
        String(Int64((createdAt.timeIntervalSince1970 * 1000).rounded()))
    }

    static func apuntar(_ marca: Marca, createdAt: Date, defaults: UserDefaults = .standard) {
        guard marca.cuenta != nil || marca.categoria != nil else { return }
        var todas = leer(defaults: defaults)
        todas.removeAll { $0.clave == clave(createdAt: createdAt) }
        todas.append(Entrada(clave: clave(createdAt: createdAt), marca: marca))
        if todas.count > limite { todas.removeFirst(todas.count - limite) }
        guardar(todas, defaults: defaults)
    }

    static func marca(createdAt: Date, defaults: UserDefaults = .standard) -> Marca? {
        let buscada = clave(createdAt: createdAt)
        return leer(defaults: defaults).last { $0.clave == buscada }?.marca
    }

    /// ¿Se enseña la marca? Solo si lo que propuso la IA sigue puesto.
    static func enseña(_ marca: Marca?, cuentaActual: String?, categoriaActual: String?) -> Bool {
        guard let marca else { return false }
        let cuentaSigue = marca.cuenta.map { $0 == cuentaActual } ?? false
        let categoriaSigue = marca.categoria.map { $0 == categoriaActual } ?? false
        return cuentaSigue || categoriaSigue
    }

    // MARK: - Disco

    private struct Entrada: Codable, Equatable {
        let clave: String
        let marca: Marca
    }

    private static func leer(defaults: UserDefaults) -> [Entrada] {
        guard let data = defaults.data(forKey: key) else { return [] }
        do {
            return try JSONDecoder().decode([Entrada].self, from: data)
        } catch {
            #if DEBUG
            print("AvisoBancoSugeridos: Error: \(error)")
            #endif
            return []
        }
    }

    private static func guardar(_ entradas: [Entrada], defaults: UserDefaults) {
        do {
            defaults.set(try JSONEncoder().encode(entradas), forKey: key)
        } catch {
            #if DEBUG
            print("AvisoBancoSugeridos: Error: \(error)")
            #endif
        }
    }
}
