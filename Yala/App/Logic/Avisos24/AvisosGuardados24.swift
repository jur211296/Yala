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

/// El chip de la Bandeja donde vive un aviso (chip Avisos, variante B, 14-dic-2026).
nonisolated enum ChipAviso24: String, Equatable, Sendable {
    /// Lo que vence: la franja «Por vencer» de Pendientes. También lo que abre un borrador.
    case pendientes
    /// Todo lo demás que se guarda.
    case avisos
}

/// Las secciones de la lista del chip Avisos.
nonisolated enum DiaAviso24: Int, CaseIterable, Comparable, Sendable {
    case hoy, ayer, estaSemana, antes

    static func < (a: DiaAviso24, b: DiaAviso24) -> Bool { a.rawValue < b.rawValue }
}

/// Una sección de la lista del chip: su día y sus avisos, el más nuevo arriba.
nonisolated struct GrupoDiaAviso24: Equatable, Identifiable, Sendable {
    let dia: DiaAviso24
    let avisos: [AvisoGuardado24]
    var id: Int { dia.rawValue }
}

/// Lo puro de la lista: orden, tope, no leídos, qué va a cada chip y por día.
nonisolated enum AvisosGuardados24Logica {

    /// Se guardan los últimos 100 y nada de más de 30 días.
    static let tope = 100
    static let vida: TimeInterval = 30 * 86_400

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

    /// Los del chip Avisos: todo lo guardado menos lo que vence. El más nuevo arriba.
    static func delChip(_ lista: [AvisoGuardado24]) -> [AvisoGuardado24] {
        lista.filter { !$0.tipo.vaEnPendientes }.sorted { $0.fecha > $1.fecha }
    }

    /// El número del chip: los no leídos del chip. Los vencimientos no cuentan.
    static func noLeidosDelChip(_ lista: [AvisoGuardado24]) -> Int { noLeidos(delChip(lista)) }

    /// La franja «Por vencer» de Pendientes: los vencimientos sin leer. Abrir uno lo deja leído y sale de aquí.
    static func porVencer(_ lista: [AvisoGuardado24]) -> [AvisoGuardado24] {
        lista.filter { $0.tipo.vaEnPendientes && !$0.leido }.sorted { $0.fecha > $1.fecha }
    }

    /// El día de un aviso: hoy, ayer, de 2 a 7 días atrás («Esta semana») o antes. Por días de calendario, no por horas:
    /// lo de anoche a las 23:50 es «Ayer» aunque haga diez minutos. Una fecha futura (reloj cambiado) cuenta como hoy.
    static func dia(de fecha: Date, ahora: Date, calendar: Calendar = .current) -> DiaAviso24 {
        let hoy = calendar.startOfDay(for: ahora)
        let inicio = calendar.startOfDay(for: fecha)
        if inicio >= hoy { return .hoy }
        guard let ayer = calendar.date(byAdding: .day, value: -1, to: hoy),
              let semana = calendar.date(byAdding: .day, value: -7, to: hoy) else { return .antes }
        if inicio >= ayer { return .ayer }
        if inicio >= semana { return .estaSemana }
        return .antes
    }

    /// La lista del chip Avisos, por día y en orden: solo las secciones con algo.
    static func porDia(_ lista: [AvisoGuardado24], ahora: Date, calendar: Calendar = .current) -> [GrupoDiaAviso24] {
        let delChip = delChip(lista)
        let agrupados = Dictionary(grouping: delChip) { dia(de: $0.fecha, ahora: ahora, calendar: calendar) }
        return DiaAviso24.allCases.compactMap { dia in
            guard let avisos = agrupados[dia], !avisos.isEmpty else { return nil }
            return GrupoDiaAviso24(dia: dia, avisos: avisos)
        }
    }

    /// El chip que abre la Bandeja al tocar una notificación con este destino, o `nil` si el destino no es la Bandeja.
    /// Un borrador (`inbox/…`) o un vencimiento abren Pendientes; otro aviso guardado con destino `inbox`, Avisos.
    static func chipAlTocar(destino: String, guardados: [AvisoGuardado24]) -> ChipAviso24? {
        guard destino == "inbox" || destino.hasPrefix("inbox/") else { return nil }
        guard destino == "inbox",
              let aviso = guardados.first(where: { $0.destino == destino }) else { return .pendientes }
        return aviso.tipo.vaEnPendientes ? .pendientes : .avisos
    }
}

/// El chip que pidió el toque de una notificación, hasta que la Bandeja lo lea. En memoria: si la app se cierra antes,
/// la Bandeja abre en Pendientes, como siempre. Caduca a los dos minutos para no mover el chip de una Bandeja abierta
/// mucho después a mano.
nonisolated enum Avisos24ChipPedido {
    static let vida: TimeInterval = 120
    static let llego = Notification.Name("avisos24.chipPedido")

    nonisolated(unsafe) private static var pedido: (chip: ChipAviso24, fecha: Date)?

    static func pedir(_ chip: ChipAviso24, ahora: Date = .now) {
        pedido = (chip, ahora)
        NotificationCenter.default.post(name: llego, object: nil)
    }

    /// Lo devuelve una vez; caducado o ya leído, `nil`.
    static func consumir(ahora: Date = .now) -> ChipAviso24? {
        guard let actual = pedido else { return nil }
        pedido = nil
        return ahora.timeIntervalSince(actual.fecha) < vida ? actual.chip : nil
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

    /// Tocar un aviso en iOS lo deja leído también aquí: se reconoce por su destino. Si el destino abre la Bandeja, apunta
    /// el chip que le toca (`Avisos24ChipPedido`).
    static func marcarLeidoPorDestino(_ destino: String) {
        guard case .lista(let lista) = leerCrudo() else { return }
        if let chip = AvisosGuardados24Logica.chipAlTocar(destino: destino, guardados: lista) {
            Avisos24ChipPedido.pedir(chip)
        }
        guard lista.contains(where: { $0.destino == destino && !$0.leido }) else { return }
        escribir(lista.map { var a = $0; if a.destino == destino { a.leido = true }; return a })
    }

    /// «Marcar todo como leído» del chip Avisos: solo estos, para no sacar de «Por vencer» lo que nadie atendió.
    static func marcarLeidos(_ ids: Set<String>) {
        guard !ids.isEmpty else { return }
        modificar { lista in lista.map { var a = $0; if ids.contains(a.id) { a.leido = true }; return a } }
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
