//
//  Tutorial24.swift
//  Yala
//
//  «Aprende Yala» (tutoriales 2.4, parte 1): los 15 tutoriales de la biblioteca, elegidos por Jürgen el 8-dic (t2320u,
//  opciones A1 + L2 del artifact de tutoriales). Seis esenciales con su barra «N de 6» y nueve «Cuando lo necesites».
//  Cada uno dice cuánto lleva y cómo se abre: una historia corta y los pasos con el marco de las guías de Integraciones
//  (`Tutorial24GuiaView`), la guía de Integraciones tal cual (correo y Apple Pay) o «Pronto» (lo que construyen las
//  partes 2 y 3).
//

import SwiftUI

enum Tutorial24Grupo: String, CaseIterable, Sendable {
    case esencial
    case cuandoLoNecesites
}

/// Cómo se abre un tutorial.
enum Tutorial24Modo: Equatable, Sendable {
    /// Historia de tres partes y luego los pasos, con el marco de Integraciones.
    case historiaYPasos
    /// La guía de Integraciones de esa integración, sin pasos nuevos (gana Integraciones: no lleva historia delante).
    case integracion(IntegracionGuiaID)
    /// Lo construye otra parte (2 o 3). La fila dice «Pronto» y no abre nada.
    case pronto
}

enum Tutorial24: String, CaseIterable, Identifiable, Hashable, Sendable {
    // Lo esencial, en el orden de la maqueta.
    case registrar
    case cuentas
    case correo
    case bandeja
    case grupos
    case yalaIA
    // Cuando lo necesites.
    case presupuestos
    case pagos
    case importar
    case applePay
    case inicio
    case graficas
    case panel
    case categorias
    case favoritos

    var id: String { rawValue }

    var grupo: Tutorial24Grupo {
        switch self {
        case .registrar, .cuentas, .correo, .bandeja, .grupos, .yalaIA: .esencial
        default: .cuandoLoNecesites
        }
    }

    static func de(_ grupo: Tutorial24Grupo) -> [Tutorial24] { allCases.filter { $0.grupo == grupo } }

    static var esenciales: [Tutorial24] { de(.esencial) }

    /// Los minutos de la maqueta («Hazlo en tu app · 2 min»).
    var minutos: Int {
        switch self {
        case .correo, .grupos: 3
        case .applePay: 4
        case .registrar, .cuentas, .presupuestos, .pagos, .importar, .inicio: 2
        case .bandeja, .yalaIA, .graficas, .panel, .categorias, .favoritos: 1
        }
    }

    /// Nuevo en 2.4 (no estaba en la lista de 2.3).
    var esNuevo: Bool {
        switch self {
        case .correo, .grupos, .yalaIA, .inicio, .graficas: true
        default: false
        }
    }

    var modo: Tutorial24Modo {
        switch self {
        case .correo: .integracion(.correos)
        case .applePay: .integracion(.applePay)
        case .importar, .yalaIA: .pronto
        default: .historiaYPasos
        }
    }

    var icono: String {
        switch self {
        case .registrar: "plus.circle.fill"
        case .cuentas: "banknote.fill"
        case .correo: IntegracionKind.correos.icono
        case .bandeja: "tray.full.fill"
        case .grupos: "person.2.fill"
        case .yalaIA: "sparkles"
        case .presupuestos: "chart.pie.fill"
        case .pagos: "calendar.badge.clock"
        case .importar: "square.and.arrow.down.fill"
        case .applePay: IntegracionKind.applePay.icono
        case .inicio: "apps.iphone"
        case .graficas: "chart.bar.fill"
        case .panel: "rectangle.grid.2x2.fill"
        case .categorias: "tag.fill"
        case .favoritos: "star.fill"
        }
    }

    /// Los colores de las filas de hoy (`Tutorial.color`) y de Integraciones; ninguno nuevo.
    var color: Color {
        switch self {
        case .registrar, .graficas: .hotPink
        case .cuentas: .green
        case .correo: IntegracionKind.correos.color
        case .bandeja, .importar: .teal
        case .grupos, .presupuestos: .purple
        case .yalaIA: .orange
        case .pagos: .blue
        case .applePay: IntegracionKind.applePay.color
        case .inicio, .panel: .electricIndigo
        case .categorias: .orange
        case .favoritos: .yellow
        }
    }

    /// Con qué se guarda el avance de sus pasos (`IntegracionGuiaProgresoStore`). Los de Integraciones, con su clave.
    var progresoID: String {
        if case .integracion(let guia) = modo { return guia.progresoID }
        return "tutorial24.\(rawValue)"
    }

    /// Ids de XCUITest. Apple Pay conserva el de la lista de antes (`tutorial_row_guia_applePay`): abre la misma guía.
    var rowID: String {
        switch self {
        case .applePay: "tutorial_row_guia_applePay"
        case .correo: "tutorial_row_guia_correos"
        default: "tutorial24_row_\(rawValue)"
        }
    }
}

// MARK: - ¿Tienes problemas?

/// La página de la web a la que lleva «¿Tienes problemas?» de cada tutorial: la de su función en `yala-app.pe/funciones/`
/// cuando la web la tiene (`Web/src/content/seo.ts`), y si no, el índice de funciones. Correo y Apple Pay usan la de su
/// guía de Integraciones (`IntegracionesGuiasWeb`). Una página propia por tutorial es trabajo de la web (Jhon).
enum Tutorial24Web {
    static let funciones = "https://yala-app.pe/funciones/"

    static func slug(_ tutorial: Tutorial24) -> String? {
        switch tutorial {
        case .registrar: "anotar-gastos"
        case .presupuestos: "presupuestos"
        case .grupos: "dividir-gastos"
        case .yalaIA: "yala-ia"
        default: nil
        }
    }

    static func pagina(_ tutorial: Tutorial24) -> URL? {
        if case .integracion(let guia) = tutorial.modo { return IntegracionesGuiasWeb.guia(guia.kind(ia: .claude)) }
        return URL(string: slug(tutorial).map { "\(funciones)\($0)/" } ?? funciones)
    }
}
