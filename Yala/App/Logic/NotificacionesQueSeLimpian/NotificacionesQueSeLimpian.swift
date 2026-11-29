//
//  NotificacionesQueSeLimpian.swift
//  Yala
//
//  Avisos que se limpian solos (2.3, pedido de Jürgen del 29-nov): qué notificaciones se retiran y cuándo. Pura: recibe
//  los avisos ya leídos (identificador, enlace, lo que importa del `userInfo`) y el estado de la Bandeja, y devuelve los
//  identificadores que hay que retirar. Quien lee y borra en `UNUserNotificationCenter` es `NotificationService`.
//
//  Las tres clases:
//  - **General** (recordatorio de registrar, resumen o reporte del día, «hoy gastaste…», alertas de presupuesto, resúmenes
//    de pagos, aviso de la tarjeta): se retira de lo ENTREGADO apenas Yala pasa a primer plano. Lo agendado no se toca:
//    los recordatorios siguen saliendo.
//  - **De un borrador** (Apple Pay, Siri, el correo del banco, cualquier borrador de la Bandeja): se retira, entregado y
//    agendado, cuando ese borrador deja de estar pendiente (aprobado, rechazado, borrado, unido a otro) o se guarda
//    editado. Al abrir la app se queda mientras el borrador siga pendiente: es un recordatorio útil.
//  - **Intocable**: grupos (tienen su limpieza), el aviso antes del cobro de la prueba de Pro, los errores del atajo y su
//    «Vuelve a Yala completo», el aviso de banco de prueba de Yala Dev, los push que no son del correo del banco, y los
//    avisos viejos de la Bandeja que no dicen de qué borrador son.
//

import Foundation

nonisolated enum NotificacionesQueSeLimpian {

    // MARK: - Las llaves del userInfo

    /// La clave del borrador que avisa (`ClaveBorrador`), cuando el borrador ya existe al avisar.
    static let claveDraftID = "yala.draftId"
    /// La entrada de la cola de la que saldrá el borrador (`applepay:<uuid>`, `siri:<uuid>`): Apple Pay y Siri avisan antes
    /// de que la app cree el borrador.
    static let clavePendiente = "yala.pendingId"
    /// Qué es el aviso cuando no es de un borrador ni general (`shortcutError`).
    static let claveTipo = "yala.kind"
    static let tipoErrorAtajo = "shortcutError"

    /// El identificador y el hilo de un aviso de borrador: `draft-<referencia>`.
    static func identificador(referencia: String) -> String { "draft-\(referencia)" }

    /// Todo en minúsculas: se compara así en el aviso y en lo que apuntó la app.
    static func referenciaApplePay(_ id: UUID) -> String { "applepay:\(id.uuidString.lowercased())" }
    static func referenciaSiri(_ id: UUID) -> String { "siri:\(id.uuidString.lowercased())" }

    // MARK: - Lo que se lee de un aviso

    nonisolated struct Aviso: Equatable, Sendable {
        let id: String
        let deepLink: String?
        /// `yala.draftId` del aviso local.
        let claveBorrador: String?
        /// `yala.pendingId` del aviso local.
        let pendiente: String?
        /// `yala.kind` del aviso local.
        let tipo: String?
        /// `yala.mailDraftId` del push del correo del banco.
        let correo: String?
        /// Llegó por APNs.
        let esRemoto: Bool
        /// Ya está en el Centro de Notificaciones (si no, está agendado).
        let entregado: Bool

        init(id: String, deepLink: String? = nil, claveBorrador: String? = nil, pendiente: String? = nil,
             tipo: String? = nil, correo: String? = nil, esRemoto: Bool = false, entregado: Bool) {
            self.id = id
            self.deepLink = deepLink
            self.claveBorrador = claveBorrador
            self.pendiente = pendiente
            self.tipo = tipo
            self.correo = correo
            self.esRemoto = esRemoto
            self.entregado = entregado
        }
    }

    nonisolated enum Referencia: Hashable, Sendable {
        case clave(String)
        case pendiente(String)
        case correo(String)
    }

    nonisolated enum Clase: Equatable, Sendable {
        case general
        case deBorrador(Referencia)
        case intocable
    }

    /// Los identificadores que nunca se tocan aunque no lleven enlace (el aviso de la prueba de Pro).
    static func clasificar(_ aviso: Aviso, intocables: Set<String> = []) -> Clase {
        if intocables.contains(aviso.id) { return .intocable }
        if let link = aviso.deepLink, link.hasPrefix("groups/") || link == "activate-full" { return .intocable }
        if aviso.id.hasPrefix("bank-notice-test-") || aviso.tipo == tipoErrorAtajo { return .intocable }
        if let correo = aviso.correo { return .deBorrador(.correo(correo.lowercased())) }
        if let clave = aviso.claveBorrador { return .deBorrador(.clave(clave)) }
        if let pendiente = aviso.pendiente { return .deBorrador(.pendiente(pendiente.lowercased())) }
        if aviso.esRemoto || aviso.tipo != nil { return .intocable }
        if let link = aviso.deepLink, link == "inbox" || link.hasPrefix("inbox/") { return .intocable }
        return .general
    }

    // MARK: - De qué borradores es

    /// Lo que la app apuntó al crear los borradores: de qué entrada salió cada uno y qué correo es cada uno.
    nonisolated struct Vinculos: Equatable, Sendable {
        /// `applepay:<uuid>` / `siri:<uuid>` → claves de los borradores que salieron de esa entrada.
        var pendientes: [String: [String]] = [:]
        /// `mailDraftId` en minúsculas → clave del borrador (del Localizador del aviso del banco).
        var correos: [String: String] = [:]

        init(pendientes: [String: [String]] = [:], correos: [String: String] = [:]) {
            self.pendientes = pendientes
            self.correos = correos
        }

        /// Las claves de borrador de una referencia, o `nil` si todavía no se sabe (la app no creó el borrador aquí).
        func claves(de referencia: Referencia) -> [String]? {
            switch referencia {
            case .clave(let clave): return [clave]
            case .pendiente(let id): return pendientes[id.lowercased()].flatMap { $0.isEmpty ? nil : $0 }
            case .correo(let id): return correos[id].map { [$0] }
            }
        }
    }

    // MARK: - Cuándo

    /// Al pasar a primer plano: lo general entregado, y lo de borradores que ya no están pendientes (resueltos aquí, en
    /// otro dispositivo, en el widget, en Siri o en la acción de la notificación).
    static func alAbrir(_ avisos: [Aviso], pendientes: Set<String>, vinculos: Vinculos,
                        intocables: Set<String> = []) -> [String] {
        avisos.compactMap { aviso in
            switch clasificar(aviso, intocables: intocables) {
            case .general:
                return aviso.entregado ? aviso.id : nil
            case .deBorrador(let referencia):
                return resuelto(referencia, pendientes: pendientes, vinculos: vinculos) ? aviso.id : nil
            case .intocable:
                return nil
            }
        }
    }

    /// Tras un guardado de la Bandeja: solo lo de borradores que ya no están pendientes. Lo general espera a la próxima
    /// vez que se abra la app.
    static func trasCambio(_ avisos: [Aviso], pendientes: Set<String>, vinculos: Vinculos,
                           intocables: Set<String> = []) -> [String] {
        avisos.compactMap { aviso in
            guard case .deBorrador(let referencia) = clasificar(aviso, intocables: intocables) else { return nil }
            return resuelto(referencia, pendientes: pendientes, vinculos: vinculos) ? aviso.id : nil
        }
    }

    /// Al tocar un borrador concreto (guardarlo editado, aprobarlo, rechazarlo, borrarlo): sus avisos, siga o no pendiente.
    static func deBorradores(_ claves: Set<String>, en avisos: [Aviso], vinculos: Vinculos,
                             intocables: Set<String> = []) -> [String] {
        guard !claves.isEmpty else { return [] }
        return avisos.compactMap { aviso in
            guard case .deBorrador(let referencia) = clasificar(aviso, intocables: intocables),
                  let suyas = vinculos.claves(de: referencia) else { return nil }
            return claves.isDisjoint(with: suyas) ? nil : aviso.id
        }
    }

    /// Un aviso de borrador está resuelto si se sabe de qué borradores es y ninguno sigue pendiente. Si no se sabe (Apple
    /// Pay encolado que la app aún no recogió, correo creado en otro teléfono), se queda.
    static func resuelto(_ referencia: Referencia, pendientes: Set<String>, vinculos: Vinculos) -> Bool {
        guard let claves = vinculos.claves(de: referencia) else { return false }
        return pendientes.isDisjoint(with: claves)
    }
}

// MARK: - La clave de un borrador

/// La identidad de un borrador que sobrevive a la sesión: su instante de creación exacto. `InboxDraft` no tiene id propio
/// (añadirlo sería un campo nuevo de CloudKit) y un `PersistentIdentifier` guardado no vuelve a encontrar el objeto
/// (regla de SwiftData). Mismo molde que `AvisoBancoPush.Localizador`, que ya identifica así el borrador del correo.
nonisolated enum ClaveBorrador {
    /// Los 64 bits del instante, en hexadecimal: exacto y sin redondeos.
    static func de(_ creadoEn: Date) -> String {
        String(creadoEn.timeIntervalSinceReferenceDate.bitPattern, radix: 16)
    }
}

// MARK: - Lo que la app apunta

/// Entrada de la cola → claves de los borradores que salieron de ella. En `UserDefaults` de la app (solo lo leen y
/// escriben la app y sus intents, en el mismo proceso). Guarda las últimas 200: un aviso más viejo ya no sigue ahí.
nonisolated enum VinculosDeAvisos {
    static let key = "notificaciones.vinculosPendientes"
    static let limite = 200

    static func apuntar(referencia: String, claves: [String], defaults: UserDefaults = .standard) {
        guard !claves.isEmpty else { return }
        var mapa = leerCrudo(defaults)
        var entrada = mapa[referencia.lowercased()] ?? ["t": [String(Date.now.timeIntervalSince1970)], "c": []]
        entrada["c"] = Array(Set((entrada["c"] ?? []) + claves)).sorted()
        mapa[referencia.lowercased()] = entrada
        if mapa.count > limite {
            let ordenadas = mapa.sorted { (Double($0.value["t"]?.first ?? "") ?? 0) < (Double($1.value["t"]?.first ?? "") ?? 0) }
            for vieja in ordenadas.prefix(mapa.count - limite) { mapa.removeValue(forKey: vieja.key) }
        }
        defaults.set(mapa, forKey: key)
    }

    static func pendientes(defaults: UserDefaults = .standard) -> [String: [String]] {
        leerCrudo(defaults).mapValues { $0["c"] ?? [] }
    }

    static func borrar(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: key)
    }

    private static func leerCrudo(_ defaults: UserDefaults) -> [String: [String: [String]]] {
        defaults.dictionary(forKey: key) as? [String: [String: [String]]] ?? [:]
    }
}
