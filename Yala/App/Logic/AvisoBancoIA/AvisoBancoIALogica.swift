//
//  AvisoBancoIALogica.swift
//  Yala
//
//  Lo que llega por correo del banco y por Apple Pay elige cuenta y categoría con lo que ya sabe el teléfono y, si eso no
//  alcanza, con lo que propone la IA (2.3, aviso-banco-push). Desde el 29-nov-2026 el correo del banco y su IA son gratis y
//  sin cupo para todos.
//
//  Orden de mando, de lo más seguro a lo menos:
//  - Cuenta: la escalera común (`CuentaSolaAlLeer`: reglas, 4 dígitos, nombre, palabras), luego la CLASE del aviso
//    (tarjeta de crédito o débito) para separar entre varias que casan, luego la IA, y si nada decide, la regla de
//    siempre de la única cuenta en la divisa (la pone quien llama).
//  - Categoría: el historial del comercio (`MerchantMemory`) y, si no da nada, la IA.
//
//  El caso que lo motivó (27-nov, BCP, «Tarjeta de Crédito», ****9523): «BCP» casa con «BCP Crédito» y «BCP Débito», los
//  4 dígitos no estaban guardados y las dos son en soles. La clase separa las dos sin IA.
//
//  Puro: sin `@Model`. Quien lee las cuentas las traduce (`DraftBuilder.cuentaSolaCandidates`).
//

import Foundation

nonisolated enum AvisoBancoIALogica {

    /// Con qué se hizo el movimiento, como lo devuelve la lectura del gateway (`account_kind`).
    enum ClaseAviso: String, Equatable, Sendable {
        case creditCard = "credit_card"
        case debitCard = "debit_card"
        case account
        case wallet

        /// Las clases de cuenta de Yala que encajan con lo que dice el aviso. Una billetera no se separa por clase.
        var clasesDeCuenta: Set<PaymentMethodAccountLogic.AccountKind> {
            switch self {
            case .creditCard: return [.creditCard]
            case .debitCard, .account: return [.bank]
            case .wallet: return []
            }
        }
    }

    /// De dónde salió la cuenta del borrador.
    enum OrigenCuenta: Equatable, Sendable {
        /// La escalera del teléfono (con la clase del aviso si hizo falta).
        case telefono(UUID)
        /// La IA, porque el teléfono no decidió: se marca «Sugerido».
        case ia(UUID)
        /// Nada decidió: quien llama prueba la única cuenta en la divisa.
        case ninguna
        /// Dos reglas del usuario chocan: no se elige ninguna, ni siquiera por divisa.
        case choqueReglas

        var cuenta: UUID? {
            switch self {
            case .telefono(let id), .ia(let id): return id
            case .ninguna, .choqueReglas: return nil
            }
        }
    }

    /// Confianza mínima de la IA para poner una cuenta o una categoría. Por debajo, el borrador pregunta.
    static let confianzaMinima = 0.5

    /// La cuenta del borrador. `lectura` es lo que decidió la escalera con lo leído (`CuentaSolaAlLeer.leerConRegla`);
    /// `iaCuenta` y `iaConfianza`, lo que propuso la IA (llega para todos: el correo es gratis y sin cupo desde el 29-nov-2026).
    /// `divisa` desempata entre varias que casan si solo una es de esa divisa, como la escalera de siempre.
    static func elegirCuenta(
        lectura: CuentaSolaAlLeer.Lectura,
        clase: ClaseAviso?,
        divisa: String? = nil,
        iaCuenta: String?,
        iaConfianza: Double,
        candidatas: [CuentaSolaAlLeer.Cuenta]
    ) -> OrigenCuenta {
        switch lectura {
        case .elegida(let id, _):
            return .telefono(id)
        case .choqueReglas:
            return .choqueReglas
        case .varias(let ids):
            let casan = candidatas.filter { ids.contains($0.id) }
            if let id = unicaDeLaClase(entre: casan, clase: clase) { return .telefono(id) }
            let code = divisa?.uppercased().trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let enDivisa = casan.filter { !code.isEmpty && $0.currencyCode.uppercased() == code }
            if enDivisa.count == 1 { return .telefono(enDivisa[0].id) }
            // La IA elige entre las que casaron, no entre todas: si propone otra, no se le hace caso.
            if let id = cuentaDeIA(iaCuenta, confianza: iaConfianza, entre: candidatas.filter { ids.contains($0.id) }) {
                return .ia(id)
            }
            return .ninguna
        case .ninguna:
            if let id = unicaDeLaClase(entre: candidatas, clase: clase) { return .telefono(id) }
            if let id = cuentaDeIA(iaCuenta, confianza: iaConfianza, entre: candidatas) { return .ia(id) }
            return .ninguna
        }
    }

    /// La única cuenta de la clase del aviso, o `nil` si hay cero o varias (o el aviso no dice la clase).
    static func unicaDeLaClase(entre cuentas: [CuentaSolaAlLeer.Cuenta], clase: ClaseAviso?) -> UUID? {
        guard let clases = clase?.clasesDeCuenta, !clases.isEmpty else { return nil }
        let deLaClase = cuentas.filter { clases.contains($0.kind) }
        return deLaClase.count == 1 ? deLaClase[0].id : nil
    }

    /// La cuenta que nombra la IA, si existe entre `cuentas` con ese nombre exacto (sin tildes ni mayúsculas), es una
    /// sola y la IA se fía lo bastante.
    static func cuentaDeIA(_ nombre: String?, confianza: Double, entre cuentas: [CuentaSolaAlLeer.Cuenta]) -> UUID? {
        guard let nombre, confianza >= confianzaMinima else { return nil }
        let buscado = PaymentMethodAccountLogic.fold(nombre)
        guard !buscado.isEmpty else { return nil }
        let casan = cuentas.filter { PaymentMethodAccountLogic.fold($0.name) == buscado }
        return casan.count == 1 ? casan[0].id : nil
    }

    /// ¿Se pone la categoría que propone la IA? Solo si el historial del comercio no dio ninguna, hay propuesta y la IA
    /// se fía lo bastante. El nombre se casa después contra las subcategorías visibles (`DraftBuilder.matchSubcategoryByHint`).
    static func usaCategoriaDeIA(historialDio: Bool, iaCategoria: String?, iaConfianza: Double) -> Bool {
        guard !historialDio, let iaCategoria else { return false }
        return !iaCategoria.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && iaConfianza >= confianzaMinima
    }

    // MARK: - Apple Pay

    /// ¿Pide Apple Pay ayuda a la IA para este borrador? Solo con Pro, solo con el permiso de IA aceptado en su texto
    /// vigente (`AIConsentRevision.processing`, como la voz, la foto y Siri: sin él, el gasto no sale del teléfono) y
    /// solo si falta algo: con cuenta y categoría puestas, una llamada sería coste sin nada que ganar.
    static func applePayPideIA(
        esPro: Bool, permisoIA: Bool, tieneCuenta: Bool, tieneCategoria: Bool, tieneComercio: Bool
    ) -> Bool {
        esPro && permisoIA && tieneComercio && (!tieneCuenta || !tieneCategoria)
    }

    /// La frase que se le pasa a la lectura de texto (`text.parse`) para un gasto de Apple Pay: importe, comercio y, si
    /// el atajo la dio, la tarjeta. Sin nada más del teléfono.
    static func applePayFrase(importe: String, comercio: String, tarjeta: String?) -> String {
        let card = tarjeta?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return card.isEmpty
            ? "Apple Pay: \(importe) en \(comercio)"
            : "Apple Pay: \(importe) en \(comercio), pagado con \(card)"
    }

    // MARK: - Los 4 dígitos

    /// Los 4 últimos dígitos que el borrador puede ofrecer guardar en su cuenta: los del aviso, si la cuenta puesta no
    /// tiene ningún «Número de cuenta» con al menos cuatro cifras. Una cuenta que ya tiene otros no se pisa.
    static func digitosParaGuardar(evidencia: String?, numeroDeCuenta: String?) -> String? {
        guard CuentaSolaAlLeer.last4(ofAccountNumber: numeroDeCuenta) == nil,
              let evidencia, let digits = CuentaSolaAlLeer.extractLast4(from: evidencia) else { return nil }
        return digits
    }

    /// El «Número de cuenta» que se guarda: solo los 4 dígitos, enmascarados, que es lo único que se sabe.
    static func numeroDeCuentaGuardado(_ digitos: String) -> String { "••••\(digitos)" }
}
