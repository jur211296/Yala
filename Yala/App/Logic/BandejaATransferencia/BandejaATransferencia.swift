//
//  BandejaATransferencia.swift
//  Yala
//
//  Convertir un movimiento detectado de la Bandeja en una transferencia entre dos cuentas tuyas (YAL-362, Jürgen,
//  10-dic-2026: «de la bandeja un gasto se pueda convertir a transferencia»).
//
//  Qué marca a un borrador como transferencia, sin campo nuevo en `InboxDraft` (sería un campo nuevo de CloudKit y el
//  encargo no deja tocar el esquema de producción):
//
//  - **Que su subcategoría tenga el papel de transferencia** (`systemRole == .transfer`). Los selectores manuales no la
//    ofrecen nunca (`ManualSubcategoryPickerLogic`), así que solo la pone este flujo. Viaja con el borrador, y con ella
//    el borrador cuenta como completo para «Guardar los listos» y la fila enseña «Transferencia entre cuentas».
//  - **La cuenta de enfrente vive en este teléfono** (`BandejaTransferenciaMarca`), con la clave del borrador
//    (`ClaveBorrador`, su instante de creación). En otro dispositivo el borrador llega marcado pero sin la otra cuenta:
//    no se guarda de un toque ni en lote, y su editor la pide (`DraftServiceError.transferCounterpartyMissing`).
//
//  El lado lo da el signo del importe, como en todo borrador: un cargo es la salida (la cuenta detectada es el origen) y
//  un abono la entrada (la cuenta detectada es el destino).
//

import Foundation

// MARK: - La cuenta de enfrente

/// Clave del borrador → `shortcutID` de la cuenta de enfrente. En `UserDefaults` de la app; guarda las últimas 200, como
/// `VinculosDeAvisos`: un borrador más viejo ya no sigue pendiente.
nonisolated enum BandejaTransferenciaMarca {
    static let key = "bandeja.transferencia.contraparte"
    static let limite = 200

    static func apuntar(clave: String, contraparte: UUID, defaults: UserDefaults = .standard) {
        var mapa = leer(defaults)
        mapa[clave] = ["c": contraparte.uuidString, "t": String(Date.now.timeIntervalSince1970)]
        if mapa.count > limite {
            let ordenadas = mapa.sorted { (Double($0.value["t"] ?? "") ?? 0) < (Double($1.value["t"] ?? "") ?? 0) }
            for vieja in ordenadas.prefix(mapa.count - limite) { mapa.removeValue(forKey: vieja.key) }
        }
        defaults.set(mapa, forKey: key)
    }

    static func contraparte(clave: String, defaults: UserDefaults = .standard) -> UUID? {
        leer(defaults)[clave]?["c"].flatMap(UUID.init(uuidString:))
    }

    static func retirar(clave: String, defaults: UserDefaults = .standard) {
        var mapa = leer(defaults)
        guard mapa.removeValue(forKey: clave) != nil else { return }
        defaults.set(mapa, forKey: key)
    }

    private static func leer(_ defaults: UserDefaults) -> [String: [String: String]] {
        defaults.dictionary(forKey: key) as? [String: [String: String]] ?? [:]
    }
}

// MARK: - Lo que se decide sin modelos

nonisolated enum BandejaATransferenciaLogic {

    /// El borrador es la salida (su cuenta es el origen) si es un cargo.
    static func borradorEsSalida(importe: Double) -> Bool {
        importe < 0
    }

    /// Lo que sale del origen y lo que entra en el destino, en positivo. Con la misma moneda, lo mismo. Con monedas
    /// distintas, el otro lado sale de la otra pierna si llegó a la Bandeja (la cifra del banco) o, si no, de la tasa del
    /// día (`convertido`). Nunca inventa: `nil` si no hay de dónde sacarlo.
    static func importes(
        detectado: Double,
        borradorEsSalida: Bool,
        mismaMoneda: Bool,
        otraPierna: Double?,
        convertido: Double?
    ) -> (origen: Double, destino: Double)? {
        let propio = abs(detectado)
        guard propio > 0 else { return nil }
        let otro: Double
        if mismaMoneda {
            otro = propio
        } else if let otraPierna, abs(otraPierna) > 0 {
            otro = abs(otraPierna)
        } else if let convertido, convertido > 0 {
            otro = redondeado(convertido)
        } else {
            return nil
        }
        return borradorEsSalida ? (propio, otro) : (otro, propio)
    }

    /// A dos decimales, como se apunta un importe.
    static func redondeado(_ valor: Double) -> Double {
        (valor * 100).rounded() / 100
    }

    // MARK: La otra pierna

    /// Un movimiento de la Bandeja visto para emparejar.
    struct Pierna: Equatable, Sendable {
        let id: Int
        /// «2026-12-14» en la zona del teléfono.
        let dia: String
        /// Con signo: negativo sale, positivo entra.
        let importe: Double
        let moneda: String
        let cuenta: String
        let nota: String
    }

    /// La otra pierna de la transferencia entre los pendientes, o `nil`. La regla más conservadora: la de
    /// `ImportTransferPairingLogic` (mismo día, signo opuesto, cuentas distintas; misma moneda con el mismo importe, o
    /// con cambio de moneda una sola entrada y una sola salida ese día) restringida a la cuenta de enfrente que eligió la
    /// persona, y además **única**: con dos candidatas del mismo importe la lógica del import empareja la primera (son
    /// intercambiables entre archivos), aquí no se elige ninguna. Se ofrece, no se aplica sola.
    static func otraPierna(de borrador: Pierna, cuentaDeEnfrente: String, entre pendientes: [Pierna]) -> Int? {
        guard borrador.importe != 0, borrador.cuenta != cuentaDeEnfrente else { return nil }
        let candidatas = pendientes.filter {
            $0.id != borrador.id && $0.cuenta == cuentaDeEnfrente && $0.dia == borrador.dia
                && $0.importe != 0 && ($0.importe < 0) != (borrador.importe < 0)
        }
        guard !candidatas.isEmpty else { return nil }

        if candidatas.contains(where: { $0.moneda == borrador.moneda }) {
            let iguales = candidatas.filter {
                $0.moneda == borrador.moneda && diezmilesimas($0.importe) == -diezmilesimas(borrador.importe)
            }
            guard iguales.count == 1 else { return nil }
        }

        // La pata del borrador va con id −1 para no chocar con los de las candidatas.
        let propia = leg(borrador, id: -1)
        let legs = [propia] + candidatas.map { leg($0, id: $0.id) }
        let pares = ImportTransferPairingLogic.pairs(legs)
        guard let par = pares.first(where: { $0.outflow == -1 || $0.inflow == -1 }) else { return nil }
        return par.outflow == -1 ? par.inflow : par.outflow
    }

    private static func leg(_ pierna: Pierna, id: Int) -> ImportTransferPairingLogic.Leg {
        ImportTransferPairingLogic.Leg(
            id: id, day: pierna.dia, amount: diezmilesimas(pierna.importe), currencyCode: pierna.moneda,
            accountKey: pierna.cuenta, note: pierna.nota)
    }

    private static func diezmilesimas(_ valor: Double) -> Int64 {
        Int64((valor * 10_000).rounded())
    }

    /// «2026-12-14» en la zona del teléfono, el formato de las patas del import.
    static func dia(_ fecha: Date, calendar: Calendar = .current) -> String {
        let partes = calendar.dateComponents([.year, .month, .day], from: fecha)
        return String(format: "%04d-%02d-%02d", partes.year ?? 0, partes.month ?? 0, partes.day ?? 0)
    }
}
