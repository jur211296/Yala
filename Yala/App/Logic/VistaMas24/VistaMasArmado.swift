//
//  VistaMasArmado.swift
//  Yala
//
//  Vista Más 2.4 (opción B, decisión de Jürgen del 11-dic-2026): arriba, dos accesos grandes; debajo, cada sección como
//  un bloque de filas de solo título. Aquí se decide QUÉ va en cada sitio, sin vistas: qué dos accesos suben, qué filas
//  quedan en cada sección y en qué orden. Las vistas solo pintan lo que sale de aquí.
//

import Foundation

/// Un acceso de la vista Más. El `rawValue` es el sufijo de su identificador (`more_card_<rawValue>`) y lo que se guarda
/// en «Arriba, en grande»: no se renombra.
enum MoreAccess: String, CaseIterable, Identifiable {
    case panel
    case records
    case insights
    case trends
    case categories
    case budgets
    case scheduledPayments
    case installments
    case goals
    case comparativa
    case flujoDeCaja
    case groups
    case profile

    var id: String { rawValue }

    /// La sección donde vive el acceso cuando no está arriba. Panel y Registros, que hasta hoy solo existían como
    /// tarjetas grandes, bajan a «Más herramientas» si la persona sube otros dos (Registros vivía ahí antes de L8-1).
    var section: MoreSectionKind {
        switch self {
        case .insights, .trends, .categories: return .statistics
        case .budgets, .scheduledPayments, .installments, .goals: return .planning
        case .comparativa, .flujoDeCaja: return .reports
        case .panel, .records, .groups, .profile: return .tools
        }
    }
}

/// Lo que pinta la vista Más.
struct VistaMasArmado: Equatable {
    struct Seccion: Equatable, Identifiable {
        let kind: MoreSectionKind
        let accesos: [MoreAccess]
        var id: String { kind.id }
    }

    /// Los dos accesos grandes, en el orden en que se pintan (izquierda, derecha; con texto grande, arriba y abajo).
    let arriba: [MoreAccess]
    /// Las secciones con al menos una fila, en el orden de Personalizar. Una sección que se queda sin filas no sale.
    let secciones: [Seccion]

    /// Los dos accesos de arriba cuando la persona no eligió nada.
    static let arribaPorDefecto: [MoreAccess] = [.panel, .records]

    /// Los accesos que hoy existen. En «Solo gastos» Flujo de caja se oculta (el mismo criterio que el chip de Reportes).
    static func disponibles(soloGastos: Bool) -> [MoreAccess] {
        MoreAccess.allCases.filter { !(soloGastos && $0 == .flujoDeCaja) }
    }

    /// Los dos de arriba: lo guardado que siga existiendo, sin repetir, hasta dos; lo que falte se completa con Panel y
    /// Registros y, si tampoco alcanzan, con los siguientes disponibles. Nunca devuelve menos de dos.
    static func arriba(guardado: [String], soloGastos: Bool) -> [MoreAccess] {
        let disponibles = disponibles(soloGastos: soloGastos)
        var elegidos: [MoreAccess] = []
        for raw in guardado {
            guard let acceso = MoreAccess(rawValue: raw), disponibles.contains(acceso), !elegidos.contains(acceso) else {
                continue
            }
            elegidos.append(acceso)
            if elegidos.count == 2 { return elegidos }
        }
        for acceso in arribaPorDefecto + disponibles where !elegidos.contains(acceso) {
            elegidos.append(acceso)
            if elegidos.count == 2 { break }
        }
        return elegidos
    }

    /// Arma la vista entera.
    static func armar(ordenSecciones: [String], arribaGuardado: [String], soloGastos: Bool) -> VistaMasArmado {
        let arriba = arriba(guardado: arribaGuardado, soloGastos: soloGastos)
        let disponibles = disponibles(soloGastos: soloGastos)
        let secciones = MoreSectionKind.ordered(from: ordenSecciones).compactMap { kind -> Seccion? in
            let filas = disponibles.filter { $0.section == kind && !arriba.contains($0) }
            return filas.isEmpty ? nil : Seccion(kind: kind, accesos: filas)
        }
        return VistaMasArmado(arriba: arriba, secciones: secciones)
    }

    /// Lo que queda guardado al tocar un acceso en «Arriba, en grande»: siempre dos. Tocar uno que ya está arriba no
    /// cambia nada; tocar otro lo sube y sale el que llevaba más tiempo (el primero de la lista).
    static func elegirArriba(_ acceso: MoreAccess, actual: [MoreAccess]) -> [MoreAccess] {
        guard !actual.contains(acceso) else { return actual }
        return Array((actual + [acceso]).suffix(2))
    }
}
