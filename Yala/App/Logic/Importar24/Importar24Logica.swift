//
//  Importar24Logica.swift
//  Yala
//
//  Tutoriales y guías 2.4, parte 2 (opción I1 con I3 de respaldo, elegida por Jürgen el 8-dic): lo que decide el paso
//  «Empieza con tu último mes» sin tocar la pantalla. Cuándo se ofrece al llegar, cuándo sale el aviso del Panel vacío,
//  qué dice la lectura de un PDF página a página, el saldo inicial de la cuenta nueva y si leer un PDF va de regalo.
//

import Foundation

enum Importar24Logica {

    // MARK: - Marcas

    enum Clave {
        /// El paso ya se ofreció al llegar (se ofrece una vez; después, el aviso del Panel).
        static let ofrecido = "importar24.offeredOnArrival"
        /// «Recuérdamelo mañana»: desde cuándo sale el aviso del Panel vacío.
        static let recordatorio = "importar24.reminderSince"
        /// La lectura de PDF de regalo (sin Pro) ya se usó.
        static let regaloUsado = "importar24.giftReadUsed"
    }

    // MARK: - Al llegar

    /// Lo que mira el Panel para abrir el paso solo al llegar de la bienvenida.
    struct Llegada: Equatable {
        /// Primeros pasos se ve (instalación nueva con el mazo) y el Panel terminó de cargar.
        var deckShown: Bool
        var panelReady: Bool
        /// El paso 1 («Crea tu primera cuenta») sigue sin hacer ni saltar.
        var firstAccountPending: Bool
        var accountCount: Int
        var userRecordCount: Int
        var alreadyOffered: Bool
        /// Bajo `-uitest` solo con su propio gancho: los demás XCUITest con el mazo no deben ver esta pantalla.
        var uiTestBlocks: Bool
    }

    static func ofreceAlLlegar(_ llegada: Llegada) -> Bool {
        llegada.deckShown && llegada.panelReady && llegada.firstAccountPending
            && llegada.accountCount == 0 && llegada.userRecordCount == 0
            && !llegada.alreadyOffered && !llegada.uiTestBlocks
    }

    // MARK: - Aviso del Panel vacío (I3)

    /// El aviso sale tras «Recuérdamelo mañana» mientras el Panel no tenga registros, y se va con el primero.
    static func muestraAviso(deckShown: Bool, recordatorioDesde: Date?, userRecordCount: Int) -> Bool {
        deckShown && recordatorioDesde != nil && userRecordCount == 0
    }

    /// Desde el día siguiente al pedido dice «Te lo recordamos hoy»; el mismo día, «Tu Panel está vacío».
    static func avisoEsRecordatorio(desde: Date, now: Date, calendar: Calendar = .current) -> Bool {
        calendar.startOfDay(for: now) > calendar.startOfDay(for: desde)
    }

    // MARK: - Leer un PDF página a página

    /// Lo que dio cada página: registros leídos, ninguno (portada, condiciones) o un fallo.
    enum PaginaLeida: Equatable {
        case leida(registros: Int)
        case vacia
        case fallo(ImageEntryFailure)

        var outcome: ImageReadOutcome {
            switch self {
            case .leida: .read
            case .vacia: .empty
            case .fallo(let failure): .failed(failure)
            }
        }
    }

    /// El final de la lectura. Usa la misma regla que la hoja de la foto (`ImageEntryFlowLogic.result`): una página vacía
    /// junto a páginas leídas no es un fallo; sin ninguna leída, manda el fallo que la persona puede arreglar.
    enum Desenlace: Equatable {
        /// Se leyeron todas las páginas con registros.
        case completo(registros: Int)
        /// Unas páginas se leyeron y otras no: «Leí 28 de las páginas 1 y 2» · «Seguir con los 28».
        case parcial(registros: Int, leidas: [Int], fallidas: [Int])
        /// Ninguna página trae registros.
        case nada
        case fallo(ImageEntryFailure)
    }

    /// `paginas[i]` es la página `i + 1`.
    static func desenlace(_ paginas: [PaginaLeida]) -> Desenlace {
        let registros = paginas.reduce(0) { total, pagina in
            if case .leida(let n) = pagina { return total + n }
            return total
        }
        switch ImageEntryFlowLogic.result(for: paginas.map(\.outcome)) {
        case .failure(.noAmount):
            return .nada
        case .failure(let failure):
            return .fallo(failure)
        case .review(let failedPhotos):
            guard failedPhotos > 0 else { return .completo(registros: registros) }
            var leidas: [Int] = []
            var fallidas: [Int] = []
            for (indice, pagina) in paginas.enumerated() {
                switch pagina {
                case .leida: leidas.append(indice + 1)
                case .fallo: fallidas.append(indice + 1)
                case .vacia: break
                }
            }
            return .parcial(registros: registros, leidas: leidas, fallidas: fallidas)
        }
    }

    // MARK: - La cuenta nueva

    /// El saldo inicial para que, con todo lo importado aprobado, la cuenta diga lo mismo que el banco: el saldo del
    /// estado de cuenta es el del final del período, y los registros importados ya lo forman. Sin saldo escrito, `nil`
    /// (la cuenta empieza en cero, como hoy).
    static func saldoInicial(saldoFinal: Double?, sumaImportada: Double) -> Double? {
        guard let saldoFinal, saldoFinal.isFinite, sumaImportada.isFinite else { return nil }
        let inicial = saldoFinal - sumaImportada
        return abs(inicial) < 0.005 ? nil : (inicial * 100).rounded() / 100
    }

    /// El saldo escrito por la persona, en su forma local («3,482.60», «3.482,60», «-120»). `nil` si está vacío o no se
    /// entiende.
    static func saldo(desde texto: String, locale: Locale = .current) -> Double? {
        let limpio = texto.trimmingCharacters(in: .whitespacesAndNewlines)
            .filter { $0.isNumber || $0 == "," || $0 == "." || $0 == "-" || $0 == "−" }
            .replacingOccurrences(of: "−", with: "-")
        guard !limpio.isEmpty, limpio != "-" else { return nil }
        let negativo = limpio.hasPrefix("-")
        let digitos = limpio.replacingOccurrences(of: "-", with: "")
        // El último separador con uno o dos dígitos detrás es el decimal; los demás, de miles.
        let separadores = digitos.indices.filter { digitos[$0] == "," || digitos[$0] == "." }
        var entero = digitos
        var decimales = ""
        if let ultimo = separadores.last {
            let detras = digitos[digitos.index(after: ultimo)...]
            if (1...2).contains(detras.count) {
                entero = String(digitos[..<ultimo])
                decimales = String(detras)
            }
        }
        entero = entero.filter(\.isNumber)
        guard !entero.isEmpty || !decimales.isEmpty else { return nil }
        guard let valor = Double("\(entero.isEmpty ? "0" : entero).\(decimales.isEmpty ? "0" : decimales)") else {
            return nil
        }
        return negativo ? -valor : valor
    }

    /// La moneda de la cuenta nueva: la del documento si escribe una sola; si no, la principal.
    nonisolated static func monedaDeLaCuenta(documento: String?, principal: String) -> String {
        guard let documento, CurrencyCode(rawValue: documento) != nil else { return principal }
        return documento
    }

    // MARK: - Sin Pro

    enum AccesoPDF: Equatable {
        /// Con Pro.
        case libre
        /// Sin Pro, la primera lectura va de regalo (como la prueba de Primeros pasos).
        case regalo
        /// Sin Pro y con el regalo ya usado: se ofrece Pro.
        case oferta
    }

    static func accesoPDF(isPro: Bool, regaloUsado: Bool) -> AccesoPDF {
        if isPro { return .libre }
        return regaloUsado ? .oferta : .regalo
    }

    /// El regalo se gasta solo si se leyó algo: un PDF que no se pudo leer no se cobra.
    static func gastaElRegalo(_ desenlace: Desenlace) -> Bool {
        switch desenlace {
        case .completo, .parcial: true
        case .nada, .fallo: false
        }
    }
}
