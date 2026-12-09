//
//  AvisosGuardados24.swift
//  Yala
//
//  Bandeja › Avisos: lo que Yala avisó (sonara o no), para verlo dentro de la app. Se guarda en un JSON del App Group y
//  NO en SwiftData: no se sincroniza entre teléfonos (cada uno tiene sus avisos) y así no toca el esquema de CloudKit. La
//  extensión de notificaciones escribe en el mismo archivo los push de Grupos que llegan de noche.
//

import Foundation

/// Un aviso guardado.
nonisolated struct AvisoGuardado24: Codable, Equatable, Identifiable, Sendable {
    let id: String
    let tipoRaw: String
    let titulo: String
    let cuerpo: String
    /// A dónde lleva al tocarlo (el mismo enlace del aviso).
    let destino: String?
    let fecha: Date
    var leido: Bool

    var tipo: TipoAviso24 { TipoAviso24(rawValue: tipoRaw) ?? .otro }
    var nivel: NivelAviso24 { tipo.nivel }
}

/// Lo puro de la lista: orden, tope, no leídos.
nonisolated enum AvisosGuardados24Logica {

    /// Se guardan los últimos 100 y nada de más de 30 días.
    static let tope = 100
    static let vida: TimeInterval = 30 * 86_400
    /// La Bandeja enseña dos arriba; el resto en «Ver los N».
    static let enLaBandeja = 2

    static func agregando(_ aviso: AvisoGuardado24, a lista: [AvisoGuardado24], ahora: Date) -> [AvisoGuardado24] {
        var nueva = lista.filter { $0.id != aviso.id }
        nueva.append(aviso)
        return vigentes(nueva, ahora: ahora)
    }

    static func vigentes(_ lista: [AvisoGuardado24], ahora: Date) -> [AvisoGuardado24] {
        let ordenada = lista
            .filter { ahora.timeIntervalSince($0.fecha) < vida }
            .sorted { $0.fecha > $1.fecha }
        return Array(ordenada.prefix(tope))
    }

    static func noLeidos(_ lista: [AvisoGuardado24]) -> Int { lista.filter { !$0.leido }.count }

    /// Los de arriba de la Bandeja: primero los no leídos, después los más nuevos.
    static func destacados(_ lista: [AvisoGuardado24]) -> [AvisoGuardado24] {
        let orden = lista.sorted {
            if $0.leido != $1.leido { return !$0.leido }
            return $0.fecha > $1.fecha
        }
        return Array(orden.prefix(enLaBandeja))
    }
}

/// El archivo. Una lectura que falla devuelve la lista vacía y NO se escribe encima (no se pisa lo que no se leyó).
nonisolated enum AvisosGuardados24Almacen {

    static let carpeta = "Avisos24"
    static let archivo = "avisos.json"

    /// Para las pruebas: apunta el archivo a otro sitio.
    nonisolated(unsafe) static var carpetaDePrueba: URL?

    static func url() -> URL? {
        if let carpetaDePrueba { return carpetaDePrueba.appendingPathComponent(archivo) }
        let base = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: WidgetURLHelper.appGroupIdentifier)
            ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        return base?.appendingPathComponent(carpeta, isDirectory: true).appendingPathComponent(archivo)
    }

    private enum Lectura { case lista([AvisoGuardado24]), ilegible }

    private static func leerCrudo() -> Lectura {
        guard let url = url() else { return .ilegible }
        guard FileManager.default.fileExists(atPath: url.path) else { return .lista([]) }
        do {
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .secondsSince1970
            return .lista(try decoder.decode([AvisoGuardado24].self, from: data))
        } catch {
            #if DEBUG
            print("AvisosGuardados24Almacen: Error: \(error)")
            #endif
            return .ilegible
        }
    }

    static func leer(ahora: Date = .now) -> [AvisoGuardado24] {
        if case .lista(let lista) = leerCrudo() { return AvisosGuardados24Logica.vigentes(lista, ahora: ahora) }
        return []
    }

    @discardableResult
    private static func escribir(_ lista: [AvisoGuardado24]) -> Bool {
        guard let url = url() else { return false }
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .secondsSince1970
            try encoder.encode(lista).write(to: url, options: [.atomic])
            NotificationCenter.default.post(name: cambiaron, object: nil)
            return true
        } catch {
            #if DEBUG
            print("AvisosGuardados24Almacen: Error: \(error)")
            #endif
            return false
        }
    }

    private static func modificar(_ cambio: ([AvisoGuardado24]) -> [AvisoGuardado24]) {
        guard case .lista(let lista) = leerCrudo() else { return }
        escribir(cambio(lista))
    }

    static func agregar(_ aviso: AvisoGuardado24, ahora: Date = .now) {
        modificar { AvisosGuardados24Logica.agregando(aviso, a: $0, ahora: ahora) }
    }

    static func marcarLeido(_ id: String) {
        modificar { lista in lista.map { var a = $0; if a.id == id { a.leido = true }; return a } }
    }

    /// Tocar un aviso en iOS lo deja leído también aquí: se reconoce por su destino.
    static func marcarLeidoPorDestino(_ destino: String) {
        guard case .lista(let lista) = leerCrudo(), lista.contains(where: { $0.destino == destino && !$0.leido }) else { return }
        escribir(lista.map { var a = $0; if a.destino == destino { a.leido = true }; return a })
    }

    static func marcarTodosLeidos() {
        modificar { lista in lista.map { var a = $0; a.leido = true; return a } }
    }

    static func descartar(_ id: String) {
        modificar { $0.filter { $0.id != id } }
    }

    /// Frontera de cuenta: los avisos llevan importes y nombres de la cuenta que se va.
    static func borrarTodo() {
        guard let url = url(), FileManager.default.fileExists(atPath: url.path) else { return }
        do {
            try FileManager.default.removeItem(at: url)
            NotificationCenter.default.post(name: cambiaron, object: nil)
        } catch {
            #if DEBUG
            print("AvisosGuardados24Almacen: Error: \(error)")
            #endif
        }
    }

    static let cambiaron = Notification.Name("avisos24.cambiaron")
}
