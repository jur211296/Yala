//
//  DevolucionesEBandeja.swift
//  Yala
//
//  Marcar un ingreso de la Bandeja como devolución de un gasto (propuesta E, pieza 7; YAL-926).
//
//  Hasta aprobar no se une nada: el gasto elegido se apunta **en este teléfono**, con la clave del borrador, como la
//  cuenta de enfrente de una transferencia (`BandejaTransferenciaMarca`). Así no hace falta un campo nuevo en
//  `InboxDraft` ni en la nube. El borrador se guarda SIN subcategoría: en otro dispositivo la pide, y nunca entra solo
//  como un ingreso normal.
//

import Foundation
import SwiftData

// MARK: - El gasto apuntado

/// Clave del borrador → cómo volver a encontrar su gasto. En `UserDefaults` de la app; guarda los últimos 200.
nonisolated enum BandejaDevolucionMarca {
    static let key = "bandeja.devolucion.gasto"
    static let limite = 200

    /// Un `PersistentIdentifier` no sirve en disco: el instante de creación no cambia, y lo demás desempata.
    struct Gasto: Equatable {
        var createdAt: Date
        var syncID: UUID?
        var date: Date
        var amount: Double
    }

    static func apuntar(clave: String, gasto: Gasto, defaults: UserDefaults = .standard) {
        var mapa = leer(defaults)
        var entrada: [String: Any] = [
            "creado": gasto.createdAt.timeIntervalSinceReferenceDate,
            "fecha": gasto.date.timeIntervalSinceReferenceDate,
            "importe": gasto.amount,
            "t": Date.now.timeIntervalSinceReferenceDate,
        ]
        if let syncID = gasto.syncID { entrada["sync"] = syncID.uuidString }
        mapa[clave] = entrada
        if mapa.count > limite {
            let ordenadas = mapa.sorted { ($0.value["t"] as? Double ?? 0) < ($1.value["t"] as? Double ?? 0) }
            for vieja in ordenadas.prefix(mapa.count - limite) { mapa.removeValue(forKey: vieja.key) }
        }
        defaults.set(mapa, forKey: key)
    }

    static func gasto(clave: String, defaults: UserDefaults = .standard) -> Gasto? {
        guard let entrada = leer(defaults)[clave], let creado = entrada["creado"] as? Double,
              let fecha = entrada["fecha"] as? Double, let importe = entrada["importe"] as? Double else { return nil }
        return Gasto(
            createdAt: Date(timeIntervalSinceReferenceDate: creado),
            syncID: (entrada["sync"] as? String).flatMap(UUID.init(uuidString:)),
            date: Date(timeIntervalSinceReferenceDate: fecha), amount: importe)
    }

    static func retirar(clave: String, defaults: UserDefaults = .standard) {
        var mapa = leer(defaults)
        guard mapa.removeValue(forKey: clave) != nil else { return }
        defaults.set(mapa, forKey: key)
    }

    private static func leer(_ defaults: UserDefaults) -> [String: [String: Any]] {
        defaults.dictionary(forKey: key) as? [String: [String: Any]] ?? [:]
    }
}

extension InboxDraft {
    /// Es un ingreso al que la persona le eligió un gasto. No se guarda de un toque ni en lote: el lote no une nada, y
    /// guardarlo sin unir perdería su elección.
    var tieneGastoApuntado: Bool {
        guard let amount, amount > 0, !isFromGroup else { return false }
        return BandejaDevolucionMarca.gasto(clave: ClaveBorrador.de(createdAt)) != nil
    }
}

// MARK: - El gasto elegido en el editor

/// El gasto elegido y lo que ya le devolvieron los demás, para «Tu parte pasa de … a …».
struct GastoElegidoEnBandeja {
    private let elegido: TransactionItem
    /// En la moneda del gasto.
    private let otras: [Double]
    private let dudaDeOtras: Double

    init(_ gasto: TransactionItem, context: ModelContext) {
        elegido = gasto
        do {
            let suyas = try DevolucionesService.devoluciones(de: gasto, context: context).map {
                GroupBridgeStatsAdjustment.refundInExpenseCurrency(
                    $0, expense: gasto, converter: CurrencyConverter.shared)
            }
            otras = suyas.map(\.value)
            dudaDeOtras = suyas.reduce(0) { $0 + $1.approximateMagnitude }
        } catch {
            #if DEBUG
            print("GastoElegidoEnBandeja: Error: reading the refunds of the expense: \(error)")
            #endif
            otras = []
            dudaDeOtras = 0
        }
    }

    /// `nil` si se borró con el editor abierto: en iOS 27.x leer un modelo borrado aborta.
    var gasto: TransactionItem? {
        elegido.isDeleted || elegido.modelContext == nil ? nil : elegido
    }

    /// Cómo queda tu parte al aprobar. `nil` sin monto.
    func previa(importe: Double?, divisa: String, fecha: Date) -> VistaPreviaDevolucion? {
        guard let gasto, let importe, importe > 0 else { return nil }
        var esta = importe
        var duda = 0.0
        if divisa != gasto.currencyCode {
            let convertido = CurrencyConverter.shared.convertChecked(
                Decimal(importe), from: divisa, to: gasto.currencyCode, on: fecha)
            esta = (convertido.amount as NSDecimalNumber).doubleValue
            duda = convertido.quality.isExact ? 0 : esta
        }
        return VistaPreviaDevolucion(
            gasto: gasto.amount, otras: otras, esta: esta, dudaDeOtras: dudaDeOtras, dudaDeEsta: duda)
    }
}

// MARK: - Apuntar y aprobar

extension DraftService {

    /// El gasto apuntado para este borrador, si sigue pudiendo recibir devoluciones.
    static func gastoApuntado(de draft: InboxDraft, in context: ModelContext) -> TransactionItem? {
        guard draft.tieneGastoApuntado,
              let apuntado = BandejaDevolucionMarca.gasto(clave: ClaveBorrador.de(draft.createdAt)) else { return nil }
        // La nube recorta el instante al milisegundo.
        let desde = apuntado.createdAt.addingTimeInterval(-0.001)
        let hasta = apuntado.createdAt.addingTimeInterval(0.001)
        do {
            let candidatos = try context.fetch(FetchDescriptor<TransactionItem>(
                predicate: #Predicate { $0.createdAt >= desde && $0.createdAt <= hasta }))
            let gasto = candidatos.first { apuntado.syncID != nil && $0.syncID == apuntado.syncID }
                ?? candidatos.first { $0.amount == apuntado.amount && $0.date == apuntado.date }
            guard let gasto, DevolucionesService.puedeRecibirDevoluciones(gasto, context: context) else { return nil }
            return gasto
        } catch {
            #if DEBUG
            print("DraftService: Error: fetch del gasto de una devolución: \(error)")
            #endif
            return nil
        }
    }

    /// Apunta el gasto de un borrador que se guarda sin aprobar, o retira el que tuviera. Con gasto, el borrador queda sin
    /// subcategoría.
    static func apuntarGasto(_ gasto: TransactionItem?, en draft: InboxDraft) {
        let clave = ClaveBorrador.de(draft.createdAt)
        guard let gasto else {
            BandejaDevolucionMarca.retirar(clave: clave)
            return
        }
        draft.subcategory = nil
        BandejaDevolucionMarca.apuntar(clave: clave, gasto: .init(
            createdAt: gasto.createdAt, syncID: gasto.syncID, date: gasto.date, amount: gasto.amount))
    }
}
