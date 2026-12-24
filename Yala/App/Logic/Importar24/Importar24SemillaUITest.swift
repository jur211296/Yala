//
//  Importar24SemillaUITest.swift
//  Yala
//
//  SOLO DEBUG. «Empieza con tu último mes» en XCUITest y capturas, sin IA y sin tocar `UITestHooks` (es de todos):
//
//  - `-uitest-importar24`: el Panel puede abrir el paso al llegar (bajo `-uitest` está callado, para que los demás
//    XCUITest con el mazo no lo vean).
//  - `-uitest-importar24-lectura <completa|parcial|vacia|clave|tiempo|tiempoTodas>`: «Elegir el archivo» no abre Archivos. Usa un estado de
//    cuenta INVENTADO de 3 páginas («BANCO DE PRUEBA»), con contraseña `1234` en `clave`, y cada página «se lee» con los
//    registros de abajo. En `parcial` la página 3 falla; en `vacia`, ninguna trae registros; en
//    `tiempo` a la 3 se le agota la espera, y en `tiempoTodas`, a las tres (card YAL-732). La página 1 escribe «PEN» y
//    las otras dos no: la herencia de moneda entre páginas también se ve.
//  - `-uitest-importar24-tabla`: lo mismo con un CSV inventado en el formato de Yala.
//
//  Ningún dato sale de un estado de cuenta real.
//

import Foundation
import SwiftData
import UIKit

enum Importar24SemillaUITest {
    static let argumentoLlegada = "-uitest-importar24"
    static let argumentoLectura = "-uitest-importar24-lectura"
    static let argumentoTabla = "-uitest-importar24-tabla"
    static let clave = "1234"

    enum Perfil: String {
        case completa, parcial, vacia, clave, tiempo, tiempoTodas
    }

    private static var argumentos: [String] { ProcessInfo.processInfo.arguments }

    /// Bajo `-uitest`, el paso solo se abre al llegar con su gancho.
    static var permiteLlegada: Bool {
        #if DEBUG
        return argumentos.contains(argumentoLlegada)
        #else
        return false
        #endif
    }

    /// Las marcas del paso sobreviven a `-uitest-reset` (no limpia `UserDefaults` entero, `testing.md`): con el gancho
    /// puesto, cada arranque las rebobina, o la segunda prueba encontraría el paso «ya ofrecido».
    static func rebobinarMarcasSiHaceFalta() {
        #if DEBUG
        guard argumentos.contains("-uitest-reset"), permiteLlegada else { return }
        for clave in [Importar24Logica.Clave.ofrecido, Importar24Logica.Clave.recordatorio,
                      Importar24Logica.Clave.regaloUsado] {
            UserDefaults.standard.removeObject(forKey: clave)
        }
        #endif
    }

    /// Con `-uitest-skip-onboarding` y sin semilla no hay categorías (las siembra la bienvenida), y sin ellas ningún
    /// registro leído queda completo para guardarse. Aquí se siembran las de siempre, como al terminar el alta.
    static func sembrarCategoriasSiHaceFalta(context: ModelContext) {
        #if DEBUG
        guard permiteLlegada else { return }
        do {
            guard try context.fetchCount(FetchDescriptor<Category>()) == 0 else { return }
        } catch {
            print("Importar24SemillaUITest: Error: contando categorías: \(error)")
            return
        }
        _ = seedDefaultCategoriesOnUserRequest(in: context)
        #endif
    }

    static var perfil: Perfil? {
        #if DEBUG
        guard let indice = argumentos.firstIndex(of: argumentoLectura), indice + 1 < argumentos.count else { return nil }
        return Perfil(rawValue: argumentos[indice + 1])
        #else
        return nil
        #endif
    }

    static var usaTabla: Bool {
        #if DEBUG
        return argumentos.contains(argumentoTabla)
        #else
        return false
        #endif
    }

    // MARK: - El PDF inventado

    static let nombreDelArchivo = "estado-de-cuenta-PRUEBA.pdf"

    /// Tres páginas con texto de relleno. Lo que «se lee» no sale de aquí sino de `respuesta(pagina:)`.
    static func pdf(conClave: Bool) -> Data {
        let formato = UIGraphicsPDFRendererFormat()
        if conClave {
            formato.documentInfo = [
                kCGPDFContextUserPassword as String: clave,
                kCGPDFContextOwnerPassword as String: clave,
            ]
        }
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 595, height: 842), format: formato)
        return renderer.pdfData { contexto in
            for pagina in 1...3 {
                contexto.beginPage()
                let texto = "BANCO DE PRUEBA · Estado de cuenta inventado · página \(pagina) de 3"
                texto.draw(at: CGPoint(x: 40, y: 60), withAttributes: [.font: UIFont.systemFont(ofSize: 14)])
            }
        }
    }

    // MARK: - Lo que «se lee»

    /// Un día del mes pasado, para que los registros caigan siempre en el mes anterior al de la prueba.
    private static func diaDelMesPasado(_ dia: Int, now: Date = .now) -> String {
        var calendario = Calendar(identifier: .gregorian)
        calendario.timeZone = .current
        let inicioDeEsteMes = calendario.date(from: calendario.dateComponents([.year, .month], from: now)) ?? now
        let inicioDelPasado = calendario.date(byAdding: .month, value: -1, to: inicioDeEsteMes) ?? now
        let fecha = calendario.date(byAdding: .day, value: dia - 1, to: inicioDelPasado) ?? now
        let formato = DateFormatter()
        formato.calendar = calendario
        formato.locale = Locale(identifier: "en_US_POSIX")
        formato.dateFormat = "yyyy-MM-dd"
        return formato.string(from: fecha)
    }

    private static func movimiento(_ comercio: String, _ monto: Double, dia: Int, tipo: String, moneda: String?) -> VisionTransaction {
        VisionTransaction(amount: monto, date: diaDelMesPasado(dia), merchant: comercio, note: nil, currency: moneda,
                          merchantKind: tipo)
    }

    static func respuesta(pagina: Int, perfil: Perfil) throws -> VisionResponse {
        let confianza = VisionConfidence(overall: 0.9, imageType: 0.9)
        if perfil == .vacia { return VisionResponse(imageType: "unknown", transactions: [], confidence: confianza) }
        if perfil == .tiempoTodas { throw VisionError.networkError(URLError(.timedOut)) }
        switch pagina {
        case 1:
            return VisionResponse(imageType: "list", transactions: [
                movimiento("PRUEBA Supermercado", -84.90, dia: 26, tipo: "supermarket", moneda: "PEN"),
                movimiento("PRUEBA Delivery", -38.50, dia: 27, tipo: "restaurant", moneda: "PEN"),
                movimiento("PRUEBA Taxi", -16.20, dia: 27, tipo: "transport", moneda: "PEN"),
            ], confidence: confianza)
        case 2:
            return VisionResponse(imageType: "list", transactions: [
                movimiento("PRUEBA Farmacia", -32.80, dia: 28, tipo: "pharmacy", moneda: nil),
                movimiento("PRUEBA Luz", -112.40, dia: 29, tipo: "utilities", moneda: nil),
                movimiento("PRUEBA Café", -12.50, dia: 30, tipo: "restaurant", moneda: nil),
            ], confidence: confianza)
        default:
            if perfil == .parcial { throw VisionError.invalidResponse }
            if perfil == .tiempo { throw VisionError.networkError(URLError(.timedOut)) }
            return VisionResponse(imageType: "list", transactions: [
                movimiento("PRUEBA Streaming", -44.90, dia: 30, tipo: "subscription", moneda: nil),
                movimiento("PRUEBA Restaurante", -27.90, dia: 30, tipo: "restaurant", moneda: nil),
            ], confidence: confianza)
        }
    }

    /// La lectura falsa, con una pausa corta para que se vea «Leyendo».
    static func lectura(_ perfil: Perfil) -> EstadoDeCuentaLector.Lectura {
        { _, numero in
            try await Task.sleep(for: .milliseconds(300))
            return try respuesta(pagina: numero, perfil: perfil)
        }
    }

    // MARK: - La tabla inventada

    /// Un CSV con las columnas de Yala, en un fichero temporal.
    static func csv() throws -> URL {
        let filas = [
            "date,amount,currency,category,subcategory,note",
            "\(diaDelMesPasado(26)),-84.90,PEN,PRUEBA Comida,PRUEBA Súper,PRUEBA Supermercado",
            "\(diaDelMesPasado(28)),-32.80,PEN,PRUEBA Salud,PRUEBA Farmacia,PRUEBA Farmacia",
            "\(diaDelMesPasado(30)),-12.50,PEN,PRUEBA Comida,PRUEBA Café,PRUEBA Café",
        ]
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("tabla-PRUEBA.csv")
        try filas.joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
        return url
    }
}
