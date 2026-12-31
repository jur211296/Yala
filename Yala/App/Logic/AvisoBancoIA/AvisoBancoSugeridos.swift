//
//  AvisoBancoSugeridos.swift
//  Yala
//
//  La marca «Sugerido por Yala IA» de la Bandeja (2.3, aviso-banco-push). El modelo del borrador no tiene dónde guardar
//  que la cuenta o la categoría las propuso la IA, y cambiarlo pediría un campo nuevo en CloudKit (fuera del encargo).
//  Se apunta en ESTE teléfono, por el instante de creación del borrador, y la fila la enseña mientras la cuenta o la
//  categoría sigan siendo las propuestas: si la persona las cambia, la marca se va sola.
//
//  Desde la 2.4 (YAL-877) las últimas 50 viajan también en una preferencia sincronizada, `PrefSyncKey.bandejaSugeridosIA`, por
//  el canal del diseño de las tarjetas: sin campo nuevo en CloudKit ni en Supabase. Así la enseñan la web
//  (`webapp/src/worker/lecturas/bandeja.ts`, que lee el mismo formato) y los otros teléfonos. Con dos teléfonos que apuntan
//  a la vez gana el último: a lo sumo se pierde una marca, nunca un dato.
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

        let texto = agregar(marca, clave: clave(createdAt: createdAt), a: defaults.string(forKey: claveSincronizada) ?? "")
        // Con un almacén de test, solo ese almacén: un test no encola preferencias.
        guard defaults === UserDefaults.standard else {
            defaults.set(texto, forKey: claveSincronizada)
            return
        }
        Task { @MainActor in
            // Se vuelve a leer: puede haber llegado otra marca entre medias.
            let actual = UserDefaults.standard.string(forKey: claveSincronizada) ?? ""
            PreferenceSyncService.shared.set(
                string: agregar(marca, clave: clave(createdAt: createdAt), a: actual), forKey: claveSincronizada)
        }
    }

    static func marca(createdAt: Date, defaults: UserDefaults = .standard) -> Marca? {
        let buscada = clave(createdAt: createdAt)
        return leer(defaults: defaults).last { $0.clave == buscada }?.marca
            ?? sincronizada(clave: buscada, en: defaults.string(forKey: claveSincronizada) ?? "")
    }

    // MARK: - La que viaja

    static let claveSincronizada = PrefSyncKey.bandejaSugeridosIA.rawValue
    /// Las que viajan: un borrador sin revisar rara vez espera más que esto, y el texto se queda en unos 5 KB.
    static let limiteSincronizado = 50

    /// «instante:cuenta:subcategoría», separadas por coma; un hueco vacío es «no la propuso».
    static func agregar(_ marca: Marca, clave: String, a texto: String) -> String {
        var entradas = texto.split(separator: ",").map(String.init)
        entradas.removeAll { $0.hasPrefix("\(clave):") }
        entradas.append("\(clave):\(marca.cuenta ?? ""):\(marca.categoria ?? "")")
        return entradas.suffix(limiteSincronizado).joined(separator: ",")
    }

    /// El instante puede bailar un milisegundo al pasar por la nube.
    static func sincronizada(clave: String, en texto: String) -> Marca? {
        guard let buscado = Int64(clave) else { return nil }
        for entrada in texto.split(separator: ",").reversed() {
            let partes = entrada.split(separator: ":", omittingEmptySubsequences: false).map(String.init)
            guard partes.count == 3, let instante = Int64(partes[0]), abs(instante - buscado) <= 1 else { continue }
            return Marca(cuenta: partes[1].isEmpty ? nil : partes[1], categoria: partes[2].isEmpty ? nil : partes[2])
        }
        return nil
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
