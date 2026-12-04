//
//  ResumenBandeja.swift
//  Yala
//
//  Notificación sin duplicar (2.3): lo mínimo de la Bandeja que necesita la extensión de notificaciones
//  (`YalaNotificacionSinDuplicar`) para saber si el correo del banco que acaba de llegar es un gasto que ya está en la
//  Bandeja por otra fuente.
//
//  Por qué un resumen y no el almacén: el almacén de SwiftData vive en el App Group, así que la extensión podría abrir el
//  archivo, pero tendría que montar otro `ModelContainer` con los 21 modelos en un segundo proceso. Eso ya se probó con los
//  atajos de Apple Pay y Siri y dejaba una ventana de reconciliación que vaciaba la app hasta relanzar (por eso los
//  intents encolan en el App Group y no abren SwiftData). Además la extensión tiene un techo de memoria de ~24 MB.
//
//  Qué guarda, por consumo pendiente: importe, moneda, fecha y si trae hora, cuenta (su id), últimos 4, comercio y la
//  fuente de cada borrador unido. Nunca saldos, notas aparte del comercio, categorías ni nombres de cuenta. Lo escribe la
//  app cada vez que cambia la Bandeja (`ResumenBandejaEscritor`) y se borra en las fronteras de cuenta (cerrar sesión,
//  vaciar datos), igual que las notificaciones entregadas.
//
//  Este fichero lo compilan la app y la extensión: solo Foundation.
//

import Foundation

nonisolated struct ResumenBandeja: Codable, Equatable, Sendable {

    static let versionActual = 1

    var version: Int
    var escritoEn: Date
    var consumos: [Consumo]
    /// Las tasas EXACTAS de los días de los pendientes (pulido 2.3, 30-nov-2026): con ellas la extensión compara un
    /// cargo en otra moneda con la misma regla que la Bandeja. Opcional: un resumen escrito antes se sigue leyendo, y
    /// sin tasa del día el aviso sale aparte, como antes.
    var tasas: [TasasDelDia]?

    init(version: Int = ResumenBandeja.versionActual, escritoEn: Date, consumos: [Consumo], tasas: [TasasDelDia]? = nil) {
        self.version = version
        self.escritoEn = escritoEn
        self.consumos = consumos
        self.tasas = tasas
    }

    /// Cuánto vale una unidad de cada moneda en `aMoneda` un día, con la tasa exacta de ese día. Solo entra lo exacto: una
    /// tasa aproximada o arrastrada la Bandeja solo la usa para preguntar, y el aviso sale aparte igual sin ella.
    nonisolated struct TasasDelDia: Codable, Equatable, Sendable {
        /// `AAAA-MM-DD` en el calendario del teléfono (`ResumenBandeja.clave(dia:calendar:)`).
        let dia: String
        let aMoneda: String
        let factores: [String: Double]
    }

    /// La clave del día de una fecha en el calendario del teléfono: la app escribe y la extensión lee con la misma.
    static func clave(dia fecha: Date, calendar: Calendar) -> String {
        let partes = calendar.dateComponents([.year, .month, .day], from: fecha)
        return String(format: "%04d-%02d-%02d", partes.year ?? 0, partes.month ?? 0, partes.day ?? 0)
    }

    /// Un pendiente de la Bandeja y lo que ya tiene unido.
    nonisolated struct Consumo: Codable, Equatable, Sendable {
        /// La clave del borrador que lo sostiene (`ClaveBorrador`).
        let clave: String
        /// El primero es el que sostiene; después, lo que absorbió de otras fuentes.
        let miembros: [Miembro]
    }

    /// Lo que dijo una fuente de un consumo. Los mismos campos que `InboxMatchLogic.Candidate`.
    nonisolated struct Miembro: Codable, Equatable, Sendable {
        /// `InboxMatchLogic.Source.rawValue`.
        let fuente: String
        /// Con signo: gasto negativo, ingreso positivo.
        let importe: Double
        let moneda: String?
        let fecha: Date
        let conHora: Bool
        let cuenta: UUID?
        let ultimos4: String?
        let comercio: String?
    }
}

/// Lo que la extensión ya dijo que estaba unido y la app aún no recogió: un correo cuyo aviso salió con el texto de unión
/// ocupa la fuente «correo» de su consumo. Sin esto, un segundo correo del mismo importe —que es OTRO cargo: cada fuente
/// cuenta cada pago una vez— también diría «ya está unido».
nonisolated struct PrediccionUnion: Codable, Equatable, Sendable {
    /// El id del borrador del servidor (`mailDraftId`).
    let referencia: String
    /// El consumo al que se unió.
    let clave: String
    let miembro: ResumenBandeja.Miembro
    let creadaEn: Date
}

/// Los dos archivos en el App Group. Lecturas que fallan devuelven `nil` o vacío: quien lee deja el aviso como estaba.
nonisolated enum ResumenBandejaAlmacen {

    static let carpeta = "NotificacionSinDuplicar"
    static let archivoResumen = "resumen-bandeja.json"
    static let archivoPredicciones = "predicciones.json"
    /// Una predicción vive como mucho esto: la app recoge el correo al abrirse, y el emparejador mira 72 h.
    static let vidaPrediccion: TimeInterval = 3 * 86_400
    static let maximoPredicciones = 50

    /// La carpeta en el App Group, o `nil` si el App Group no está (tests sin entitlement).
    static func carpetaURL(appGroup: String) -> URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)?
            .appendingPathComponent(carpeta, isDirectory: true)
    }

    // MARK: Resumen

    static func leerResumen(en carpeta: URL) -> ResumenBandeja? {
        let url = carpeta.appendingPathComponent(archivoResumen)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        do {
            let data = try Data(contentsOf: url)
            let resumen = try decoder.decode(ResumenBandeja.self, from: data)
            return resumen.version == ResumenBandeja.versionActual ? resumen : nil
        } catch {
            #if DEBUG
            print("ResumenBandejaAlmacen: Error: \(error)")
            #endif
            return nil
        }
    }

    @discardableResult
    static func escribirResumen(_ resumen: ResumenBandeja, en carpeta: URL) -> Bool {
        escribir(resumen, nombre: archivoResumen, en: carpeta)
    }

    // MARK: Predicciones

    static func leerPredicciones(en carpeta: URL, ahora: Date) -> [PrediccionUnion] {
        let url = carpeta.appendingPathComponent(archivoPredicciones)
        guard FileManager.default.fileExists(atPath: url.path) else { return [] }
        do {
            let data = try Data(contentsOf: url)
            return vigentes(try decoder.decode([PrediccionUnion].self, from: data), ahora: ahora)
        } catch {
            #if DEBUG
            print("ResumenBandejaAlmacen: Error: \(error)")
            #endif
            return []
        }
    }

    @discardableResult
    static func apuntarPrediccion(_ prediccion: PrediccionUnion, en carpeta: URL, ahora: Date) -> Bool {
        var lista = leerPredicciones(en: carpeta, ahora: ahora).filter { $0.referencia != prediccion.referencia }
        lista.append(prediccion)
        return escribir(Array(lista.suffix(maximoPredicciones)), nombre: archivoPredicciones, en: carpeta)
    }

    static func vigentes(_ lista: [PrediccionUnion], ahora: Date) -> [PrediccionUnion] {
        lista.filter { ahora.timeIntervalSince($0.creadaEn) < vidaPrediccion && $0.creadaEn <= ahora.addingTimeInterval(60) }
    }

    // MARK: Borrar

    /// Frontera de cuenta: el resumen y las predicciones llevan importes y comercios de quien se va.
    static func borrarTodo(en carpeta: URL) {
        for nombre in [archivoResumen, archivoPredicciones] {
            let url = carpeta.appendingPathComponent(nombre)
            guard FileManager.default.fileExists(atPath: url.path) else { continue }
            do {
                try FileManager.default.removeItem(at: url)
            } catch {
                #if DEBUG
                print("ResumenBandejaAlmacen: Error: \(error)")
                #endif
            }
        }
    }

    // MARK: Privado

    private static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return decoder
    }

    private static func escribir<T: Encodable>(_ valor: T, nombre: String, en carpeta: URL) -> Bool {
        do {
            try FileManager.default.createDirectory(at: carpeta, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .secondsSince1970
            let data = try encoder.encode(valor)
            // La extensión corre con el teléfono bloqueado: legible desde el primer desbloqueo tras encender.
            try data.write(to: carpeta.appendingPathComponent(nombre),
                           options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            return true
        } catch {
            #if DEBUG
            print("ResumenBandejaAlmacen: Error: \(error)")
            #endif
            return false
        }
    }
}
