//
//  AvisoBancoSugeridos.swift
//  Yala
//
//  La marca «Sugerido por Yala IA» de la Bandeja (2.3, aviso-banco-push). La fila la enseña mientras la cuenta o la
//  categoría sigan siendo las propuestas: si la persona las cambia, la marca se va sola.
//
//  Dónde vive: en el propio pendiente, `InboxDraft.aiSuggestionRaw` (YAL-937), que viaja con él a iCloud, a la nube y a la
//  web. `apuntar` la guarda primero en ESTE teléfono, por el instante de creación del borrador, y la copia al pendiente en
//  cuanto está en disco (`copiarAlPendiente`): así ninguno de los tres servicios que apuntan sabe del campo.
//
//  Respaldo: las últimas 50 siguen viajando en una preferencia sincronizada, `PrefSyncKey.bandejaSugeridosIA` (YAL-877). La
//  leen un iPhone sin actualizar y la web (`webapp/src/worker/lecturas/bandeja.ts`) mientras el pendiente no traiga la suya.
//

import Foundation
import SwiftData

nonisolated enum AvisoBancoSugeridos {

    struct Marca: Codable, Equatable, Sendable {
        /// `shortcutID` de la cuenta que propuso la IA, si propuso cuenta.
        var cuenta: String?
        /// `shortcutID` de la subcategoría que propuso la IA, si propuso categoría.
        var categoria: String?

        init(cuenta: String? = nil, categoria: String? = nil) {
            self.cuenta = cuenta
            self.categoria = categoria
        }

        /// La de `InboxDraft.aiSuggestionRaw`: «cuenta:subcategoría». `nil` si no propone nada o no se entiende.
        init?(guardada: String?) {
            guard let partes = guardada?.split(separator: ":", omittingEmptySubsequences: false).map(String.init),
                  partes.count == 2, !(partes[0].isEmpty && partes[1].isEmpty) else { return nil }
            self.init(cuenta: partes[0].isEmpty ? nil : partes[0], categoria: partes[1].isEmpty ? nil : partes[1])
        }

        var guardada: String { "\(cuenta ?? ""):\(categoria ?? "")" }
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
            // Y al pendiente. Aquí y no en quien apunta: el correo apunta antes de guardar su tanda.
            if let context = PersonalContainerHost.shared.container?.mainContext {
                copiarAlPendiente(context: context, recienApuntado: createdAt)
            }
        }
    }

    /// Copia al pendiente las marcas que solo están en el teléfono: la que se acaba de apuntar y, al arrancar, las de una
    /// versión anterior. Solo a pendientes con el campo vacío y con lo propuesto aún puesto. No toca `updatedAt`: la persona
    /// no cambió nada. `recienApuntado` se copia aunque ya tuviera otra: la IA puede proponer la cuenta al llegar y la categoría
    /// después, y vale la última, como en el teléfono. Devuelve cuántas copió.
    @MainActor @discardableResult
    static func copiarAlPendiente(
        context: ModelContext, recienApuntado: Date? = nil, defaults: UserDefaults = .standard
    ) -> Int {
        // Sin ninguna apuntada, ni una lectura: es el caso de casi todo el mundo en cada arranque.
        guard defaults.data(forKey: key) != nil || !(defaults.string(forKey: claveSincronizada) ?? "").isEmpty else { return 0 }
        let pendiente = DraftStatus.pending.rawValue
        let reciente = recienApuntado ?? .distantPast
        var copiados: [(draft: InboxDraft, antes: String?)] = []
        do {
            let drafts = try context.fetch(FetchDescriptor<InboxDraft>(
                predicate: #Predicate<InboxDraft> {
                    $0.statusRaw == pendiente && ($0.aiSuggestionRaw == nil || $0.createdAt == reciente)
                }))
            guard !drafts.isEmpty else { return 0 }
            // Las apuntadas se leen una vez, no una por pendiente.
            let apuntadas = Dictionary(leer(defaults: defaults).map { ($0.clave, $0.marca) }, uniquingKeysWith: { $1 })
            let texto = defaults.string(forKey: claveSincronizada) ?? ""
            for draft in drafts {
                let buscada = clave(createdAt: draft.createdAt)
                guard let marca = apuntadas[buscada] ?? sincronizada(clave: buscada, en: texto),
                      enseña(marca, cuentaActual: draft.account?.shortcutID.uuidString,
                             categoriaActual: draft.subcategory?.shortcutID.uuidString),
                      draft.aiSuggestionRaw != marca.guardada else { continue }
                copiados.append((draft, draft.aiSuggestionRaw))
                draft.aiSuggestionRaw = marca.guardada
            }
            guard !copiados.isEmpty else { return 0 }
            SaveBreadcrumb.willSave("AvisoBancoSugeridos.copiarAlPendiente")
            try context.save()
            SaveBreadcrumb.didSave("AvisoBancoSugeridos.copiarAlPendiente")
            return copiados.count
        } catch {
            #if DEBUG
            print("AvisoBancoSugeridos: Error: \(error)")
            #endif
            // El contexto es compartido: se deshace SOLO lo de aquí, sin `rollback`. La siguiente copia lo reintenta.
            for (draft, antes) in copiados { draft.aiSuggestionRaw = antes }
            return 0
        }
    }

    /// ¿Enseña este borrador «Sugerido por Yala IA»? Manda la marca del pendiente; sin ella, la del teléfono o la preferencia.
    @MainActor
    static func enseña(en draft: InboxDraft, defaults: UserDefaults = .standard) -> Bool {
        guard draft.status == .pending else { return false }
        return enseña(Marca(guardada: draft.aiSuggestionRaw) ?? marca(createdAt: draft.createdAt, defaults: defaults),
                      cuentaActual: draft.account?.shortcutID.uuidString,
                      categoriaActual: draft.subcategory?.shortcutID.uuidString)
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
