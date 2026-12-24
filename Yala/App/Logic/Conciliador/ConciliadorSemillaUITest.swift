//
//  ConciliadorSemillaUITest.swift
//  Yala
//
//  SOLO DEBUG. El conciliador en XCUITest y capturas, sin IA y sin tocar `UITestHooks` (es de todos):
//
//  - `-uitest-conciliador <datos|cuadra|vacio|error|tiempo|otra|nada|parejas|signos>`: siembra la cuenta «PRUEBA Sueldo» (PEN) con sus registros
//    del mes pasado y hace que «PDF» y «Fotos» no abran nada: usan un estado de cuenta INVENTADO de 2 páginas («BANCO DE
//    PRUEBA») y cada página «se lee» con los movimientos de abajo.
//      · `datos`: 3 coinciden (uno con otro nombre), 1 con otro monto, 1 solo en Yala, 4 faltan y 1 fuera del mes.
//      · `cuadra`: el banco dice lo mismo que Yala.
//      · `vacio`: Yala no tiene nada ese mes.
//      · `error`: la página 2 falla.
//      · `tiempo`: a la página 2 se le agota la espera.
//      · `otra`: el estado de cuenta está en USD.
//      · `nada`: no se lee ningún movimiento.
//      · `tarjeta` (card YAL-565, para la parte 2): en vez de «PRUEBA Sueldo» siembra la tarjeta «PRUEBA Visa» (S/, corte
//        el 20, pago el 10) con su línea «PRUEBA Visa US$», una compra en 6 cuotas de antes del ciclo, un pago a la
//        tarjeta desde «PRUEBA Ahorros» y un consumo en cada moneda. Lo leído trae: el consumo y el pago que coinciden, la
//        «CUOTA 02/06» de la compra (va a «cuotas ya registradas»), un faltante en S/, el consumo en US$ que coincide, un
//        faltante en US$ y un taxi fuera del ciclo. El período es el último ciclo cerrado (`ConciliadorTarjeta`).
//      · `cuotas` (YAL-715): la misma tarjeta con un estado de cuenta que trae además la tabla de compras en cuotas. Falta
//        «Electro Andina» (con interés); «Viajes Horizonte» tiene una cuota anterior como gasto suelto; «Zapatería Andariega»
//        ya está como un solo gasto y el banco dice su total; «Muebles Nogal» también, pero el banco solo escribe
//        «CUOTA 02/06». Sin «PRUEBA» delante: con esa palabra en los dos lados, todos los nombres se parecerían.
//      · `signos` (card YAL-732): la misma tarjeta, con una página en la que los consumos entran como ingreso y un movimiento
//        sin comercio ni nota, como deja el modelo algunas transferencias.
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
    static let nombreDeLaTarjeta = "PRUEBA Visa"
    static let nombreDeLaLineaUSD = "PRUEBA Visa US$"
    /// Los días de la tarjeta sembrada.
    static let diaDeCorte = 20
    static let diaDePago = 10

    enum Perfil: String {
        case datos, cuadra, vacio, error, tiempo, otra, nada, tarjeta, parejas, cuotas, signos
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
        if argumentos.contains("-uitest-reset") { ConciliadorIAServicio.retirarPermiso() }
        #endif
    }

    // MARK: - La cuenta y sus registros

    /// Una vez por proceso, y solo si la cuenta aún no está: la siembra la tarjeta de cuenta del Panel al aparecer.
    static func sembrarSiHaceFalta(context: ModelContext) {
        #if DEBUG
        guard let perfil, !yaSembrado else { return }
        yaSembrado = true
        prepararRegalo()
        if perfil == .tarjeta || perfil == .cuotas || perfil == .signos {
            sembrarTarjeta(context: context, conCuotas: perfil == .cuotas)
            return
        }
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
        if perfil == .parejas {
            registro("PRUEBA Sueldo", 3_500, dia: 3, en: cuenta, context: context)
            // Sin «PRUEBA» delante: con esa palabra en los dos lados, los nombres se parecerían.
            registro("Compras de la semana", -84.90, dia: 6, en: cuenta, context: context)
            registro("Trattoria Luna", -48.50, dia: 10, en: cuenta, context: context)
            registro("Cine Andino", -20.50, dia: 15, en: cuenta, context: context)
            registro("Corte de pelo", -60, dia: 20, en: cuenta, context: context)
            registro("Taxi en efectivo", -25, dia: 26, en: cuenta, context: context)
        } else if perfil != .vacio {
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

    // MARK: - La tarjeta (perfil `tarjeta`)

    /// El ciclo que el conciliador ofrece en la tarjeta: el último cerrado.
    static var ciclo: DateInterval {
        ConciliadorTarjeta.periodoPorDefecto(statementDay: diaDeCorte, paymentDay: diaDePago)
    }

    private static func fecha(diaDelCiclo dia: Int) -> Date {
        let inicio = Calendar.current.date(byAdding: .day, value: dia - 1, to: ciclo.start) ?? ciclo.start
        return Calendar.current.date(byAdding: .hour, value: 12, to: inicio) ?? inicio
    }

    private static func sembrarTarjeta(context: ModelContext, conCuotas: Bool) {
        #if DEBUG
        let nombre = nombreDeLaTarjeta
        do {
            let existentes = try context.fetch(FetchDescriptor<Account>(predicate: #Predicate<Account> { $0.name == nombre }))
            guard existentes.isEmpty else { return }
        } catch {
            print("ConciliadorSemillaUITest: Error: buscando la tarjeta: \(error)")
            return
        }
        let visa = Account(name: nombre, currencyCode: "PEN", colorHex: "#1A1F71", iconName: "creditcard",
                           type: AccountType.creditCard.rawValue)
        visa.creditCardStatementDay = diaDeCorte
        visa.creditCardPaymentDay = diaDePago
        context.insert(visa)
        let dolares = Account(name: nombreDeLaLineaUSD, currencyCode: "USD", colorHex: "#1A1F71", iconName: "creditcard",
                              type: AccountType.creditCard.rawValue)
        dolares.parentAccountID = visa.shortcutID
        context.insert(dolares)
        let ahorros = Account(name: "PRUEBA Ahorros", currencyCode: "PEN", colorHex: "#0F7A80",
                              iconName: "building.columns", type: AccountType.savings.rawValue)
        context.insert(ahorros)

        let antes = Calendar.current.date(byAdding: .day, value: -15, to: ciclo.start) ?? ciclo.start
        // Con cuotas, la tarjeta ya estaba en Yala antes de las compras que se proponen.
        let desde = conCuotas ? Calendar.current.date(byAdding: .day, value: -150, to: ciclo.start) ?? antes : antes
        registro("PRUEBA Deuda anterior", -300, fecha: desde, en: visa, context: context)
        if conCuotas {
            registro("Viajes Horizonte", -200, fecha: antesDelCiclo(10), en: visa, context: context)
            registro("Zapatería Andariega", -480, fecha: antesDelCiclo(12), en: visa, context: context)
            registro("Muebles Nogal", -900, fecha: antesDelCiclo(18), en: visa, context: context)
        }
        registro("PRUEBA Saldo Ahorros", 5_000, fecha: antes, en: ahorros, context: context)

        // La compra en 6 cuotas sin intereses, del ciclo anterior: su primera cuota se pagó con el corte pasado, así que
        // este estado de cuenta trae la 2 de 6 (S/ 100).
        let compra = TransactionItem(date: Calendar.current.date(byAdding: .day, value: -10, to: ciclo.start) ?? antes,
                                     amount: -600, currencyCode: "PEN", note: "PRUEBA Celular", account: visa,
                                     amountInPreferredCurrency: -600)
        compra.isExchangeRateProvisional = false
        compra.installmentCount = 6
        compra.installmentAnnualRate = 0
        let cicloAnterior = ConciliadorTarjeta.periodo(que: ciclo.start.addingTimeInterval(-1),
                                                       statementDay: diaDeCorte, paymentDay: diaDePago)
        compra.installmentFirstDueDate = ConciliadorTarjeta.pagoDelPeriodo(
            cicloAnterior, statementDay: diaDeCorte, paymentDay: diaDePago)
        context.insert(compra)

        registro("PRUEBA Wong", -120.40, fecha: fecha(diaDelCiclo: 3), en: visa, context: context)
        let amazon = TransactionItem(date: fecha(diaDelCiclo: 5), amount: -45.99, currencyCode: "USD",
                                     note: "PRUEBA Amazon", account: dolares, exchangeRate: 3.7,
                                     amountInPreferredCurrency: -170.16)
        context.insert(amazon)

        // El pago a la tarjeta: una transferencia desde Ahorros (la pata de la tarjeta entra en positivo).
        let par = UUID().uuidString
        let sale = TransactionItem(date: fecha(diaDelCiclo: 8), amount: -500, currencyCode: "PEN",
                                   note: "PRUEBA Pago Visa", account: ahorros, amountInPreferredCurrency: -500)
        let entra = TransactionItem(date: fecha(diaDelCiclo: 8), amount: 500, currencyCode: "PEN",
                                    note: "PRUEBA Pago Visa", account: visa, amountInPreferredCurrency: 500)
        for pata in [sale, entra] {
            pata.isExchangeRateProvisional = false
            pata.balanceAdjustmentType = TransactionItem.adjustmentTypeTransfer
            pata.transferPairID = par
            context.insert(pata)
        }
        do {
            try context.save()
        } catch {
            print("ConciliadorSemillaUITest: Error: guardando la tarjeta: \(error)")
        }
        SessionState.shared.incrementDataVersion()
        #endif
    }

    private static func antesDelCiclo(_ dias: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: -dias, to: ciclo.start) ?? ciclo.start
    }

    /// El estado de cuenta del perfil `cuotas`: los movimientos en la página 1 y la tabla de cuotas en la 2.
    static func respuestaCuotas(pagina: Int, confianza: VisionConfidence) -> VisionResponse {
        func fila(_ comercio: String, _ monto: Double, dia: Int, tipo: String?, nota: String? = nil) -> VisionTransaction {
            VisionTransaction(amount: monto, date: diaDelCicloISO(dia), merchant: comercio, note: nota, currency: "PEN",
                              merchantKind: tipo)
        }
        guard pagina == 2 else {
            return VisionResponse(imageType: "list", transactions: [
                fila("PRUEBA WONG", -120.40, dia: 3, tipo: "supermarket"), fila("PRUEBA PAGO VISA", 500, dia: 8, tipo: "transfer"),
                fila("Farmacia San Juan", -32.80, dia: 12, tipo: "pharmacy"),
                VisionTransaction(amount: -45.99, date: diaDelCicloISO(5), merchant: "PRUEBA AMAZON", note: nil, currency: "USD"),
                fila("Celular", -100, dia: 12, tipo: nil, nota: "PRUEBA CELULAR CUOTA 02/06"),
                fila("Muebles Nogal", -150, dia: 28, tipo: "home", nota: "MUEBLES NOGAL CUOTA 02/06"),
            ], confidence: confianza)
        }
        func cuota(_ comercio: String, _ total: Double, hace dias: Int, _ k: Int, de n: Int, tea: Double = 0,
                   tipo: String) -> VisionInstallment {
            let plan = CuotasCalculo.plan(monto: total, tea: tea, cuotas: n)?.filas[k - 1]
            return VisionInstallment(
                purchaseDate: iso(antesDelCiclo(dias)), merchant: comercio, originalAmount: total, current: k, total: n,
                principal: plan?.capital, interest: plan?.interes, monthlyAmount: plan?.cuota, currency: "PEN", merchantKind: tipo)
        }
        return VisionResponse(imageType: "list", transactions: [], confidence: confianza, installments: [
            cuota("Electro Andina", 2_400, hace: 37, 3, de: 12, tea: 0.349, tipo: "electronics"),
            cuota("Viajes Horizonte", 1_200, hace: 20, 2, de: 6, tipo: "travel"),
            cuota("Zapatería Andariega", 480, hace: 12, 2, de: 3, tipo: "clothing"),
        ])
    }

    private static func diaDelCicloISO(_ dia: Int) -> String {
        iso(fecha(diaDelCiclo: dia))
    }

    private static func iso(_ fecha: Date) -> String {
        let formato = DateFormatter()
        formato.calendar = Calendar(identifier: .gregorian)
        formato.timeZone = .current
        formato.locale = Locale(identifier: "en_US_POSIX")
        formato.dateFormat = "yyyy-MM-dd"
        return formato.string(from: fecha)
    }

    /// Lo que «se lee» del estado de cuenta de la tarjeta: la página 1 en soles, la 2 en dólares y el taxi fuera del ciclo.
    static func respuestaTarjeta(pagina: Int) -> [VisionTransaction] {
        func fila(_ comercio: String, _ monto: Double, dia: Int, tipo: String?, moneda: String) -> VisionTransaction {
            VisionTransaction(amount: monto, date: diaDelCicloISO(dia), merchant: comercio, note: nil, currency: moneda,
                              merchantKind: tipo)
        }
        if pagina == 1 {
            return [fila("PRUEBA WONG", -120.40, dia: 3, tipo: "supermarket", moneda: "PEN"),
                    fila("PRUEBA PAGO VISA", 500, dia: 8, tipo: "transfer", moneda: "PEN"),
                    fila("CUOTA 02/06 PRUEBA CELULAR", -100, dia: 12, tipo: nil, moneda: "PEN"),
                    fila("PRUEBA RESTAURANTE", -64.50, dia: 16, tipo: "restaurant", moneda: "PEN")]
        }
        let despues = Calendar.current.date(byAdding: .day, value: 2, to: ciclo.end) ?? ciclo.end
        return [fila("PRUEBA AMAZON", -45.99, dia: 5, tipo: nil, moneda: "USD"),
                fila("PRUEBA SPOTIFY", -10.99, dia: 18, tipo: "streaming", moneda: "USD"),
                VisionTransaction(amount: -18, date: iso(despues), merchant: "PRUEBA TAXI", note: nil, currency: "PEN",
                                  merchantKind: "rideshare")]
    }

    /// Una página de la tarjeta con los consumos en positivo, como los imprime el banco. El segundo movimiento llega sin nombre.
    static func respuestaConLosSignosAlReves() -> [VisionTransaction] {
        func fila(_ comercio: String?, _ monto: Double, dia: Int, tipo: String?) -> VisionTransaction {
            VisionTransaction(amount: monto, date: diaDelCicloISO(dia), merchant: comercio, note: nil, currency: "PEN",
                              merchantKind: tipo)
        }
        return [fila("PRUEBA WONG", 120.40, dia: 3, tipo: "supermarket"),
                fila(nil, 250, dia: 6, tipo: nil),
                fila("PRUEBA GRIFO", 90, dia: 9, tipo: "fuel"),
                fila("PRUEBA FARMACIA", 32.80, dia: 12, tipo: "pharmacy"),
                fila("PRUEBA RESTAURANTE", 64.50, dia: 16, tipo: "restaurant"),
                fila("PRUEBA CINE", 38, dia: 19, tipo: "entertainment")]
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
        case .tarjeta:
            return lista(respuestaTarjeta(pagina: pagina))
        case .signos:
            return lista(pagina == 1 ? respuestaConLosSignosAlReves() : [])
        case .cuotas:
            return respuestaCuotas(pagina: pagina, confianza: confianza)
        case .parejas:
            return pagina == 1
                ? lista([movimiento("PRUEBA SUELDO", 3_500, dia: 3, tipo: "salary"),
                         movimiento("PRUEBA FARMACIA", -32.80, dia: 2, tipo: "pharmacy"),
                         movimiento("SUPERMERCADO CENTRAL", -84.90, dia: 9, tipo: "supermarket"),
                         movimiento("RAPPI*1187", -52, dia: 11, tipo: "restaurant")])
                : lista([movimiento("DLX SERVICIOS", -22, dia: 16, tipo: "entertainment"),
                         movimiento("PRUEBA BODEGA", -7.30, dia: 22, tipo: "supermarket"),
                         movimiento("IZIPAY*ESTUDIO 21", -60, dia: 23, tipo: "beauty")])
        case .cuadra:
            return pagina == 1
                ? lista([movimiento("PRUEBA SUELDO", 3_500, dia: 3, tipo: "salary"),
                         movimiento("PRUEBA WONG", -120.40, dia: 5, tipo: "supermarket"),
                         movimiento("PRUEBA NETFLIX", -44.90, dia: 9, tipo: "streaming")])
                : lista([movimiento("PRUEBA GRIFO", -150.00, dia: 12, tipo: "fuel"),
                         movimiento("PRUEBA TAXI EN EFECTIVO", -25.00, dia: 25, tipo: "rideshare")])
        case .datos, .vacio, .error, .tiempo, .otra:
            if pagina == 1 {
                return lista([movimiento("PRUEBA SUELDO", 3_500, dia: 3, tipo: "salary", moneda: moneda),
                              movimiento("PRUEBA WONG", -120.40, dia: 5, tipo: "supermarket", moneda: moneda),
                              movimiento("NFLX DIGITAL", -44.90, dia: 9, tipo: "streaming", moneda: moneda),
                              movimiento("PRUEBA GRIFO", -152.30, dia: 12, tipo: "fuel", moneda: moneda),
                              movimiento("PRUEBA DELIVERY", -38.50, dia: 14, tipo: "restaurant", moneda: moneda)])
            }
            if perfil == .error { throw VisionError.invalidResponse }
            if perfil == .tiempo { throw VisionError.networkError(URLError(.timedOut)) }
            return lista([movimiento("PRUEBA TAXI", -16.20, dia: 14, tipo: "rideshare", moneda: moneda),
                          movimiento("PRUEBA SUPERMERCADO", -84.90, dia: 22, tipo: "supermarket", moneda: moneda),
                          movimiento("PRUEBA TRANSFERENCIA", 200, dia: 28, tipo: "transfer", moneda: moneda),
                          movimiento("PRUEBA FARMACIA", -32.80, dia: 0, tipo: "pharmacy", moneda: moneda)])
        }
    }

    /// La segunda pasada falsa (`ConciliadorIAServicio.transporte`): los pares que vería el modelo en el perfil `parejas`. El
    /// del cine solo lo propone la IA; los otros tres los sospechan también las reglas del motor.
    static func respuestaIA(_ perfil: Perfil, _ peticion: ConciliadorIA.Peticion) -> ConciliadorIA.Respuesta {
        guard perfil == .parejas else { return .init(pairs: []) }
        let filas = peticion.usuario.split(separator: "\n").filter { $0.hasPrefix("- ") }
        func id(_ nombre: String) -> String? {
            filas.first { $0.contains(nombre) }?.dropFirst(2).split(separator: " ").first.map(String.init)
        }
        let pares = [("SUPERMERCADO CENTRAL", "Compras de la semana", "settlement_delay"),
                     ("RAPPI", "Trattoria Luna", "tip_or_adjustment"), ("DLX SERVICIOS", "Cine Andino", "exchange_rate"),
                     ("IZIPAY", "Corte de pelo", "merchant_alias")]
        return .init(pairs: pares.compactMap { banco, yala, motivo in
            guard let b = id(banco), let y = id(yala) else { return nil }
            return .init(bankID: b, yalaID: y, confidence: 0.9, reason: motivo)
        })
    }

    /// La lectura falsa, con una pausa corta para que se vea «Leyendo».
    static func lectura(_ perfil: Perfil) -> EstadoDeCuentaLector.Lectura {
        { _, numero in
            try await Task.sleep(for: .milliseconds(400))
            return try respuesta(pagina: numero, perfil: perfil)
        }
    }
}
