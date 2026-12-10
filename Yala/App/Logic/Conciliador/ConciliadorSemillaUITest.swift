//
//  ConciliadorSemillaUITest.swift
//  Yala
//
//  SOLO DEBUG. El conciliador en XCUITest y capturas, sin IA y sin tocar `UITestHooks` (es de todos):
//
//  - `-uitest-conciliador <datos|cuadra|vacio|error|otra|nada>`: siembra la cuenta «PRUEBA Sueldo» (PEN) con sus registros
//    del mes pasado y hace que «PDF» y «Fotos» no abran nada: usan un estado de cuenta INVENTADO de 2 páginas («BANCO DE
//    PRUEBA») y cada página «se lee» con los movimientos de abajo.
//      · `datos`: 3 coinciden (uno con otro nombre), 1 con otro monto, 1 solo en Yala, 4 faltan y 1 fuera del mes.
//      · `cuadra`: el banco dice lo mismo que Yala.
//      · `vacio`: Yala no tiene nada ese mes.
//      · `error`: la página 2 falla.
//      · `otra`: el estado de cuenta está en USD.
//      · `nada`: no se lee ningún movimiento.
//  - `-uitest-conciliador-regalo-usado`: la conciliación gratis ya se usó (la segunda pide Pro).
//  - Con `-uitest-reset`, el regalo vuelve a estar sin usar en cada arranque.
//
//  Las fechas están separadas a propósito: todos los nombres llevan «PRUEBA», así que para el motor todos «se parecen», y
//  solo la ventana de días evita parejas de otro monto que no se buscan.
//
//  Ningún dato sale de un estado de cuenta real. Todo lo sembrado se llama «PRUEBA…».
//

import Foundation
import SwiftData
import UIKit

@MainActor
enum ConciliadorSemillaUITest {
    static let argumento = "-uitest-conciliador"
    static let argumentoRegaloUsado = "-uitest-conciliador-regalo-usado"
    static let nombreDeLaCuenta = "PRUEBA Sueldo"

    enum Perfil: String {
        case datos, cuadra, vacio, error, otra, nada
    }

    private static var argumentos: [String] { ProcessInfo.processInfo.arguments }
    private static var yaSembrado = false

    static var perfil: Perfil? {
        #if DEBUG
        guard let indice = argumentos.firstIndex(of: argumento), indice + 1 < argumentos.count else { return nil }
        return Perfil(rawValue: argumentos[indice + 1])
        #else
        return nil
        #endif
    }

    /// El regalo sobrevive a `-uitest-reset` (no limpia `UserDefaults` entero, `testing.md`): con el gancho puesto, cada
    /// arranque lo deja como pide la prueba.
    static func prepararRegalo() {
        #if DEBUG
        guard perfil != nil else { return }
        if argumentos.contains(argumentoRegaloUsado) {
            UserDefaults.standard.set(true, forKey: ConciliadorLogica.Clave.regaloUsado)
        } else if argumentos.contains("-uitest-reset") {
            UserDefaults.standard.removeObject(forKey: ConciliadorLogica.Clave.regaloUsado)
        }
        #endif
    }

    // MARK: - La cuenta y sus registros

    /// Una vez por proceso, y solo si la cuenta aún no está: la siembra la tarjeta de cuenta del Panel al aparecer.
    static func sembrarSiHaceFalta(context: ModelContext) {
        #if DEBUG
        guard let perfil, !yaSembrado else { return }
        yaSembrado = true
        prepararRegalo()
        let nombre = nombreDeLaCuenta
        do {
            let existentes = try context.fetch(FetchDescriptor<Account>(predicate: #Predicate<Account> { $0.name == nombre }))
            guard existentes.isEmpty else { return }
        } catch {
            print("ConciliadorSemillaUITest: Error: buscando la cuenta: \(error)")
            return
        }
        let cuenta = Account(name: nombre, currencyCode: "PEN", colorHex: "#5457E8", iconName: "building.columns",
                             type: AccountType.checking.rawValue)
        context.insert(cuenta)
        let antes = Calendar.current.date(byAdding: .day, value: -5, to: mes.start) ?? mes.start
        registro("PRUEBA Saldo inicial", 2_000, fecha: antes, en: cuenta, context: context)
        if perfil != .vacio {
            registro("PRUEBA Sueldo", 3_500, dia: 3, en: cuenta, context: context)
            registro("PRUEBA Wong", -120.40, dia: 5, en: cuenta, context: context)
            registro("PRUEBA Netflix", -44.90, dia: 9, en: cuenta, context: context)
            registro("PRUEBA Grifo", -150.00, dia: 12, en: cuenta, context: context)
            registro("PRUEBA Taxi en efectivo", -25.00, dia: 25, en: cuenta, context: context)
        }
        let efectivo = Account(name: "PRUEBA Efectivo", currencyCode: "PEN", colorHex: "#0F7A80", iconName: "banknote",
                               type: AccountType.cash.rawValue)
        context.insert(efectivo)
        do {
            try context.save()
        } catch {
            print("ConciliadorSemillaUITest: Error: guardando la cuenta: \(error)")
        }
        SessionState.shared.incrementDataVersion()
        #endif
    }

    /// El mes que el conciliador ofrece: el pasado.
    private static var mes: DateInterval { ConciliadorLogica.mesPorDefecto() }

    private static func fecha(dia: Int) -> Date {
        let inicio = Calendar.current.date(byAdding: .day, value: dia - 1, to: mes.start) ?? mes.start
        return Calendar.current.date(byAdding: .hour, value: 12, to: inicio) ?? inicio
    }

    private static func registro(_ nota: String, _ monto: Double, dia: Int, en cuenta: Account, context: ModelContext) {
        registro(nota, monto, fecha: fecha(dia: dia), en: cuenta, context: context)
    }

    private static func registro(_ nota: String, _ monto: Double, fecha: Date, en cuenta: Account, context: ModelContext) {
        let tx = TransactionItem(date: fecha, amount: monto, currencyCode: "PEN", note: nota, account: cuenta,
                                 amountInPreferredCurrency: monto)
        // Soles a soles: no hay conversión, así que la tasa es exacta (`ManualWriteRateQualityTests` lo exige).
        tx.isExchangeRateProvisional = false
        context.insert(tx)
    }

    // MARK: - El estado de cuenta inventado

    /// Dos páginas con texto de relleno. Lo que «se lee» no sale de aquí sino de `respuesta(pagina:perfil:)`.
    static func pdf() -> Data {
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 595, height: 842))
        return renderer.pdfData { contexto in
            for pagina in 1...2 {
                contexto.beginPage()
                let texto = "BANCO DE PRUEBA · Estado de cuenta inventado · página \(pagina) de 2"
                texto.draw(at: CGPoint(x: 40, y: 60), withAttributes: [.font: UIFont.systemFont(ofSize: 14)])
            }
        }
    }

    /// Dos «fotos» del mismo estado de cuenta inventado.
    static func fotos() -> [Data] {
        (1...2).compactMap { pagina in
            let renderer = UIGraphicsImageRenderer(size: CGSize(width: 600, height: 800))
            let imagen = renderer.image { contexto in
                UIColor.white.setFill()
                contexto.fill(CGRect(x: 0, y: 0, width: 600, height: 800))
                let texto = "BANCO DE PRUEBA · foto \(pagina) de 2"
                texto.draw(at: CGPoint(x: 40, y: 60), withAttributes: [.font: UIFont.systemFont(ofSize: 18)])
            }
            return imagen.pngData()
        }
    }

    // MARK: - Lo que «se lee»

    private static func diaISO(_ dia: Int) -> String {
        let formato = DateFormatter()
        formato.calendar = Calendar(identifier: .gregorian)
        formato.timeZone = .current
        formato.locale = Locale(identifier: "en_US_POSIX")
        formato.dateFormat = "yyyy-MM-dd"
        return formato.string(from: fecha(dia: dia))
    }

    private static func movimiento(_ comercio: String, _ monto: Double, dia: Int, tipo: String,
                                   moneda: String = "PEN") -> VisionTransaction {
        VisionTransaction(amount: monto, date: diaISO(dia), merchant: comercio, note: nil, currency: moneda,
                          merchantKind: tipo)
    }

    static func respuesta(pagina: Int, perfil: Perfil) throws -> VisionResponse {
        let confianza = VisionConfidence(overall: 0.9, imageType: 0.9)
        func lista(_ movimientos: [VisionTransaction]) -> VisionResponse {
            VisionResponse(imageType: "list", transactions: movimientos, confidence: confianza)
        }
        let moneda = perfil == .otra ? "USD" : "PEN"
        switch perfil {
        case .nada:
            return VisionResponse(imageType: "unknown", transactions: [], confidence: confianza)
        case .cuadra:
            return pagina == 1
                ? lista([movimiento("PRUEBA SUELDO", 3_500, dia: 3, tipo: "salary"),
                         movimiento("PRUEBA WONG", -120.40, dia: 5, tipo: "supermarket"),
                         movimiento("PRUEBA NETFLIX", -44.90, dia: 9, tipo: "streaming")])
                : lista([movimiento("PRUEBA GRIFO", -150.00, dia: 12, tipo: "fuel"),
                         movimiento("PRUEBA TAXI EN EFECTIVO", -25.00, dia: 25, tipo: "rideshare")])
        case .datos, .vacio, .error, .otra:
            if pagina == 1 {
                return lista([movimiento("PRUEBA SUELDO", 3_500, dia: 3, tipo: "salary", moneda: moneda),
                              movimiento("PRUEBA WONG", -120.40, dia: 5, tipo: "supermarket", moneda: moneda),
                              movimiento("NFLX DIGITAL", -44.90, dia: 9, tipo: "streaming", moneda: moneda),
                              movimiento("PRUEBA GRIFO", -152.30, dia: 12, tipo: "fuel", moneda: moneda),
                              movimiento("PRUEBA DELIVERY", -38.50, dia: 14, tipo: "restaurant", moneda: moneda)])
            }
            if perfil == .error { throw VisionError.invalidResponse }
            return lista([movimiento("PRUEBA TAXI", -16.20, dia: 14, tipo: "rideshare", moneda: moneda),
                          movimiento("PRUEBA SUPERMERCADO", -84.90, dia: 22, tipo: "supermarket", moneda: moneda),
                          movimiento("PRUEBA TRANSFERENCIA", 200, dia: 28, tipo: "transfer", moneda: moneda),
                          movimiento("PRUEBA FARMACIA", -32.80, dia: 0, tipo: "pharmacy", moneda: moneda)])
        }
    }

    /// La lectura falsa, con una pausa corta para que se vea «Leyendo».
    static func lectura(_ perfil: Perfil) -> EstadoDeCuentaLector.Lectura {
        { _, numero in
            try await Task.sleep(for: .milliseconds(400))
            return try respuesta(pagina: numero, perfil: perfil)
        }
    }
}
