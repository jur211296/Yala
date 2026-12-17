//
//  BandejaIALogica.swift
//  Yala
//
//  Capa de IA liviana de la Bandeja (lote L10 de 2.3.1, pedido de Jürgen del 2-dic-2026). Lo que llega por Apple Pay, por
//  el aviso o por el correo del banco pasa por una llamada corta a la IA (`inbox.enrich`) que:
//  1. deja el nombre del comercio limpio («APPLE.COM/BILL» → «Apple»), como ya hacen la foto y la voz;
//  2. propone la subcategoría y la cuenta de la persona, con las mismas reglas de mando que el correo del banco
//     (`AvisoBancoIALogica`: solo rellena lo vacío y con confianza ≥ 0,5);
//  3. recibe los pagos planificados cercanos (nombre, importe, fecha, cuenta) y dice con cuál se junta el cargo.
//
//  **La IA nunca une sola** (Paso 0, decisión 3): su pareja solo sube un planificado de «no casa» a «se pregunta» en la
//  Bandeja, y para ese cargo retira las preguntas que solo casaban por el nombre. Las reglas de siempre
//  (`BandejaPlanificadoMatchLogic`) siguen mandando y son el respaldo cuando la IA no responde o está apagada.
//
//  Va detrás del interruptor `BANDEJA_IA` del gateway (`/config` → `ai.bandejaIA`): manda a la IA datos que la política
//  de privacidad tiene que nombrar antes, y la enciende el lote Legal de 2.3.1.
//
//  Pura: sin `@Model` ni red. El cableado vive en `BandejaIAServicio`.
//

import Foundation

nonisolated enum BandejaIALogica {

    // MARK: - Lo que se manda

    /// Por dónde llegó el cargo.
    enum Via: String, Equatable, Sendable {
        case applePay = "Apple Pay"
        case avisoBanco = "aviso del banco"
        case correoBanco = "correo del banco"
    }

    /// El cargo tal como llegó. `importe` con signo: gasto negativo, ingreso positivo.
    struct Cargo: Equatable, Sendable {
        let via: Via
        let comercio: String
        let importe: Double
        let divisa: String?
        let fecha: Date
        /// Lo que la fuente dice de con qué se pagó: la tarjeta de Wallet, o el banco y los últimos 4 del aviso.
        let medioDePago: String?
    }

    /// Un pago planificado cercano, como viaja a la IA. El `id` corto («p1») es lo que la IA devuelve en `match`: ni el
    /// identificador del pago ni nada más del teléfono sale de aquí.
    struct Candidata: Equatable, Sendable {
        let id: String
        let paymentID: UUID
        let nombre: String
        let importe: Double
        let divisa: String?
        let esEstimado: Bool
        let fecha: Date
        let cuenta: String?
    }

    struct Peticion: Equatable, Sendable {
        let sistema: String
        let usuario: String
        let candidatas: [Candidata]
    }

    /// Cuántos planificados viajan como mucho: los más cercanos en fecha.
    static let maxCandidatas = 6
    /// Cuántas subcategorías y cuentas viajan como mucho (el mismo orden de magnitud que el correo del banco).
    static let maxSubcategorias = 80
    static let maxCuentas = 30
    /// Confianza mínima para tomar una pareja (la misma que cuenta y categoría).
    static let confianzaMinima = AvisoBancoIALogica.confianzaMinima
    /// Largo máximo del nombre limpio (el del histórico de comercios en común).
    static let maxNombre = 40

    /// Las reglas de la IA. Una sola cadena, sin interpolar, para que el banco del gateway la lea tal cual
    /// (`gateway/bench/lib/bandejaIA.ts`). Los nombres de ejemplo son de marcas, nunca de la lista de la persona.
    static let sistema = """
    Ordenas un cargo que llegó a la Bandeja de Yala, una app de finanzas personales, desde Apple Pay, un aviso del banco o un correo del banco. Devuelve SOLO un JSON con el esquema pedido.

    Reglas:
    - merchant_name: el nombre comercial limpio, como lo diría una persona: sin prefijos de pasarela (DP*, IZI*, MP*, PAYPAL *, SQ *), sin sucursal, ciudad, número de tienda, razón social (SAC, SRL, EIRL) ni dominio, y con mayúscula inicial. «APPLE.COM/BILL» → «Apple», «TAMBO+ MIRAFLORES» → «Tambo», «DLC*UBER RIDES» → «Uber», «WONG SAN ISIDRO» → «Wong». Si ya está limpio, igual. Si es una persona (una transferencia), su nombre tal cual. null si el texto no dice quién cobró (un código sin marca).
    - subcategory: solo de la lista de subcategorías de la persona; copia exacto un nombre o null. Usa lo que sabes del comercio (Starbucks es una cafetería, Wong y Carrefour son supermercados, Netflix es streaming). Si el comercio no dice nada, null.
    - account: solo de la lista de cuentas de la persona; copia exacto un nombre o null. Elige solo si el medio de pago del cargo nombra esa cuenta (su banco, su tipo o su tarjeta); si dudas entre dos, null.
    - match: el id de UNA candidata que sea este mismo pago, o null. Cada candidata es un pago planificado que la persona espera (una suscripción, un servicio, un préstamo). Casa si quien cobra el cargo es quien cobra ese pago aunque los nombres no se parezcan (iCloud, Apple One, Apple Music y Apple TV los cobra «APPLE.COM/BILL»; YouTube Premium y Google One los cobra «GOOGLE»), la fecha está cerca y el importe es parecido. Si dos candidatas encajan, elige la de importe más parecido. Sin candidatas o si no estás seguro, null.
    - subcategory_confidence, account_confidence y match_confidence: de 0 a 1, cuánto te fías (0 si el campo es null).
    - No inventes: lo que no está, null.
    """

    /// La petición de un cargo: las reglas como mensaje de sistema y el cargo, las listas y las candidatas como texto.
    /// `cuentas`: solo nombres, clase y divisa (nunca saldos, números ni últimos 4). `hoy` fecha el contexto.
    static func peticion(
        cargo: Cargo, subcategoriasGasto: [String], subcategoriasIngreso: [String],
        cuentas: [CuentaSolaAlLeerPeticion.Cuenta], candidatas: [Candidata], calendar: Calendar = .current
    ) -> Peticion {
        var lineas: [String] = ["Cargo:"]
        lineas.append("- Vía: \(cargo.via.rawValue)")
        lineas.append("- Comercio: \(cargo.comercio)")
        lineas.append("- Importe: \(importeTexto(cargo.importe, divisa: cargo.divisa))")
        lineas.append("- Fecha: \(dia(cargo.fecha, calendar: calendar))")
        if let medio = cargo.medioDePago?.trimmingCharacters(in: .whitespacesAndNewlines), !medio.isEmpty {
            lineas.append("- Medio de pago: \(medio)")
        }
        let gasto = Array(subcategoriasGasto.prefix(maxSubcategorias))
        let ingreso = Array(subcategoriasIngreso.prefix(maxSubcategorias))
        if !gasto.isEmpty { lineas.append("\nSubcategorías de GASTO de la persona: \(gasto.joined(separator: ", "))") }
        if !ingreso.isEmpty { lineas.append("Subcategorías de INGRESO de la persona: \(ingreso.joined(separator: ", "))") }
        let listaCuentas = Array(cuentas.prefix(maxCuentas))
        if !listaCuentas.isEmpty {
            lineas.append("\nCuentas de la persona (nombre | clase | divisa):")
            for cuenta in listaCuentas {
                lineas.append("- \(cuenta.name) | \(claseTexto(cuenta.kind)) | \(cuenta.currencyCode)")
            }
        }
        if candidatas.isEmpty {
            lineas.append("\nCandidatas: ninguna.")
        } else {
            lineas.append("\nCandidatas (id | nombre | importe | fecha | cuenta):")
            for c in candidatas {
                let importe = importeTexto(c.importe, divisa: c.divisa) + (c.esEstimado ? " (estimado)" : " (fijo)")
                lineas.append("- \(c.id) | \(c.nombre) | \(importe) | \(dia(c.fecha, calendar: calendar)) | \(c.cuenta ?? "sin cuenta")")
            }
        }
        return Peticion(sistema: sistema, usuario: lineas.joined(separator: "\n"), candidatas: candidatas)
    }

    /// Los planificados que pueden ser este cargo: los que el emparejador de siempre no descarta por tipo, fecha, importe
    /// ni fuente (el nombre y la cuenta los decide la IA). Los más cercanos en fecha primero, como mucho `maxCandidatas`.
    static func candidatas(
        para llegada: BandejaPlanificadoMatchLogic.Arrival, entre planificados: [BandejaPlanificadoMatchLogic.Planned],
        nombreCuenta: (UUID) -> String? = { _ in nil },
        rates: InboxMatchLogic.RateConverter? = nil, calendar: Calendar = .current
    ) -> [Candidata] {
        let posibles = planificados.compactMap { planned -> (BandejaPlanificadoMatchLogic.Planned, Int)? in
            let c = BandejaPlanificadoMatchLogic.compare(llegada, planned, rates: rates, calendar: calendar)
            guard c.kind > .none, c.time > .none, c.amount > .none, c.sources > .none else { return nil }
            return (planned, c.dayGap)
        }
        return posibles
            .sorted { $0.1 != $1.1 ? $0.1 < $1.1 : $0.0.name < $1.0.name }
            .prefix(maxCandidatas)
            .enumerated()
            .map { index, item in
                Candidata(
                    id: "p\(index + 1)", paymentID: item.0.paymentID, nombre: item.0.name, importe: item.0.amount,
                    divisa: item.0.currencyCode, esEstimado: item.0.isEstimate, fecha: item.0.occurrence,
                    cuenta: item.0.accountID.flatMap(nombreCuenta))
            }
    }

    // MARK: - Cuándo se pide

    /// ¿Se llama a la IA por este cargo? Con el interruptor encendido y un comercio que leer. El correo del banco ya trae
    /// nombre, categoría y cuenta de su propia lectura: solo pide para juntarlo con un planificado cercano.
    static func pideIA(encendida: Bool, via: Via, comercio: String, hayCandidatas: Bool) -> Bool {
        guard encendida, !comercio.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        return via == .correoBanco ? hayCandidatas : true
    }

    // MARK: - Lo que vuelve

    /// La respuesta del modelo, como la fija `INBOX_ENRICH_SCHEMA` del gateway. Todo opcional al decodificar: un campo
    /// que no vino o no tiene su forma se trata como no dicho.
    struct Respuesta: Decodable, Equatable, Sendable {
        var merchantName: String?
        var subcategory: String?
        var subcategoryConfidence: Double?
        var account: String?
        var accountConfidence: Double?
        var match: String?
        var matchConfidence: Double?

        enum CodingKeys: String, CodingKey {
            case merchantName = "merchant_name"
            case subcategory
            case subcategoryConfidence = "subcategory_confidence"
            case account
            case accountConfidence = "account_confidence"
            case match
            case matchConfidence = "match_confidence"
        }

        init(merchantName: String? = nil, subcategory: String? = nil, subcategoryConfidence: Double? = nil,
             account: String? = nil, accountConfidence: Double? = nil, match: String? = nil, matchConfidence: Double? = nil) {
            self.merchantName = merchantName
            self.subcategory = subcategory
            self.subcategoryConfidence = subcategoryConfidence
            self.account = account
            self.accountConfidence = accountConfidence
            self.match = match
            self.matchConfidence = matchConfidence
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            func texto(_ key: CodingKeys) -> String? {
                do { return try c.decodeIfPresent(String.self, forKey: key) } catch { return nil }
            }
            func numero(_ key: CodingKeys) -> Double? {
                do { return try c.decodeIfPresent(Double.self, forKey: key) } catch { return nil }
            }
            merchantName = texto(.merchantName)
            subcategory = texto(.subcategory)
            subcategoryConfidence = numero(.subcategoryConfidence)
            account = texto(.account)
            accountConfidence = numero(.accountConfidence)
            match = texto(.match)
            matchConfidence = numero(.matchConfidence)
        }
    }

    /// Lo que se puede usar de la respuesta, ya validado contra lo que se mandó.
    struct Resultado: Equatable, Sendable {
        var nombreLimpio: String?
        var subcategoria: String?
        var confianzaSubcategoria: Double = 0
        var cuenta: String?
        var confianzaCuenta: Double = 0
        var pareja: UUID?
    }

    static func resultado(
        _ r: Respuesta, subcategorias: [String], cuentas: [String], candidatas: [Candidata]
    ) -> Resultado {
        var out = Resultado()
        out.nombreLimpio = nombreValido(r.merchantName)
        if let sub = enLista(r.subcategory, subcategorias) {
            out.subcategoria = sub
            out.confianzaSubcategoria = acotada(r.subcategoryConfidence)
        }
        if let cuenta = enLista(r.account, cuentas) {
            out.cuenta = cuenta
            out.confianzaCuenta = acotada(r.accountConfidence)
        }
        let id = r.match?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if let id, acotada(r.matchConfidence) >= confianzaMinima,
           let candidata = candidatas.first(where: { $0.id.lowercased() == id }) {
            out.pareja = candidata.paymentID
        }
        return out
    }

    /// Un nombre limpio usable: con alguna letra, sin saltos de línea, con el largo de un nombre de comercio y sin el
    /// prefijo de la pasarela («IZI* Beik Cafe» → «Beik Cafe», card YAL-363: no basta con pedírselo al modelo).
    static func nombreValido(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let text = MerchantCanonicalizer.quitarPrefijoPasarela(
            raw.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression))
        guard !text.isEmpty, text.count <= maxNombre,
              text.contains(where: \.isLetter) else { return nil }
        return text
    }

    /// La descripción del borrador: la limpia solo si la persona no la tocó (sigue siendo el comercio que llegó).
    static func nota(actual: String, comercioQueLlego: String, limpio: String?) -> String? {
        guard let limpio, actual.trimmingCharacters(in: .whitespacesAndNewlines)
            == comercioQueLlego.trimmingCharacters(in: .whitespacesAndNewlines), limpio != actual else { return nil }
        return limpio
    }

    // MARK: - Ayudas

    private static func enLista(_ nombre: String?, _ lista: [String]) -> String? {
        guard let nombre else { return nil }
        let buscado = PaymentMethodAccountLogic.fold(nombre)
        guard !buscado.isEmpty else { return nil }
        let casan = lista.filter { PaymentMethodAccountLogic.fold($0) == buscado }
        return casan.count == 1 ? casan[0] : nil
    }

    private static func acotada(_ v: Double?) -> Double {
        guard let v, v.isFinite else { return 0 }
        return min(1, max(0, v))
    }

    static func importeTexto(_ importe: Double, divisa: String?) -> String {
        let texto = String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), importe)
        return divisa.map { "\(texto) \($0)" } ?? texto
    }

    static func dia(_ fecha: Date, calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: fecha)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func claseTexto(_ kind: PaymentMethodAccountLogic.AccountKind) -> String {
        switch kind {
        case .cash: "efectivo"
        case .creditCard: "tarjeta de crédito"
        case .bank: "cuenta bancaria"
        case .other: "otra"
        }
    }
}
