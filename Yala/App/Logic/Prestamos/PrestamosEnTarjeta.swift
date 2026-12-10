//
//  PrestamosEnTarjeta.swift
//  Yala
//
//  Préstamos con personas (2.4): qué personas del chip «Personas» llevan la marca «Préstamo» en su tarjeta. La lleva
//  quien tiene un préstamo abierto (sin devolver entero) en su grupo de dos, en cualquiera de los dos sentidos.
//

import Foundation
import SwiftData

@MainActor
enum PrestamosEnTarjeta {

    /// Las parejas (grupo, miembro) con un préstamo abierto. Puro: recibe los pagos de cada grupo con préstamos.
    nonisolated static func abiertos(porGrupo pagos: [String: [PrestamosLogic.Pago]],
                                     miembrosDelPago: [UUID: (de: String, para: String)]) -> Set<Clave> {
        var claves: Set<Clave> = []
        for (grupo, delGrupo) in pagos {
            for prestamo in PrestamosLogic.prestamos(delGrupo) where !prestamo.estaLiquidado {
                guard let miembros = miembrosDelPago[prestamo.id] else { continue }
                claves.insert(Clave(grupo: grupo, miembro: miembros.de))
                claves.insert(Clave(grupo: grupo, miembro: miembros.para))
            }
        }
        return claves
    }

    nonisolated struct Clave: Hashable, Sendable {
        let grupo: String
        let miembro: String
    }

    /// Lee del almacén solo los grupos que tienen algún préstamo. Sin préstamos, vacío y sin más lecturas.
    static func abiertos(prestamos marcados: [SplitSettlement], context: ModelContext) -> Set<Clave> {
        let vivos = marcados.filter { !$0.isDeleted }
        guard !vivos.isEmpty else { return [] }
        var pagos: [String: [PrestamosLogic.Pago]] = [:]
        var miembros: [UUID: (de: String, para: String)] = [:]
        for zona in Set(vivos.map(\.groupZoneID)) {
            do {
                let delGrupo = try context.fetch(FetchDescriptor<SplitSettlement>(
                    predicate: #Predicate { $0.groupZoneID == zona }))
                pagos[zona] = PrestamosEnEstadisticas.pagos(de: delGrupo)
                for pago in delGrupo where !pago.isDeleted && pago.isLoan {
                    miembros[pago.id] = (pago.fromMemberID, pago.toMemberID)
                }
            } catch {
                #if DEBUG
                print("PrestamosEnTarjeta: Error fetching settlements: \(error)")
                #endif
            }
        }
        return abiertos(porGrupo: pagos, miembrosDelPago: miembros)
    }

    /// ¿La persona tiene un préstamo abierto en alguno de sus grupos?
    nonisolated static func tienePrestamo(_ persona: CompartidoPersonasLogic.Person, en claves: Set<Clave>) -> Bool {
        guard !claves.isEmpty else { return false }
        return persona.memberships.contains { claves.contains(Clave(grupo: $0.groupKey, miembro: $0.memberID)) }
    }
}
