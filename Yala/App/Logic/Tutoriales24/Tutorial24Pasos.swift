//
//  Tutorial24Pasos.swift
//  Yala
//
//  Los pasos de cada tutorial de «Aprende Yala» que se hace dentro de Yala: dónde tocar, con el nombre exacto de cada
//  botón (sale del texto que pinta la app, en el idioma de la app) y en qué app se hace. El último paso es siempre
//  «Hazlo en tu app»: lleva a la pantalla real y, donde Primeros pasos ya tiene una guía de foco, la pone encima
//  (`PlaceGuide`). Correo y Apple Pay no tienen pasos aquí: abren la guía de Integraciones.
//

import Foundation

/// En qué app se hace un paso: Yala o la pantalla de inicio del iPhone (los widgets).
enum Tutorial24App: Equatable, Sendable {
    case yala
    case pantallaDeInicio
}

struct Tutorial24Paso: Identifiable, Equatable, Sendable {
    /// `<tutorial>.<paso>`: estable, lo usan los textos y los tests.
    let id: String
    let app: Tutorial24App
    /// El dibujo del paso: el símbolo de lo que se toca. Sin texto dentro.
    let icono: String
    /// El nombre exacto de lo que se toca, si el título o el cuerpo lo llevan (`%@`).
    var nombreEnTitulo: String?
    var nombreEnCuerpo: String?
}

/// A dónde lleva «Llévame ahí» del último paso.
enum Tutorial24Destino: Equatable {
    /// Cierra Ajustes, va al Panel y pone encima la guía de foco que ya usa Primeros pasos.
    case guiaDePantalla(PlaceGuide)
    /// Lo que ya hace «Hacerlo ahora» de los tutoriales de antes (`TutorialDoItNowAction`): una pantalla de Ajustes o
    /// el formulario de nuevo registro.
    case hacerloAhora(Tutorial)
    /// Se hace fuera de Yala (la pantalla de inicio): no hay a dónde llevar.
    case fueraDeYala
}

enum Tutorial24Pasos {
    /// Las tres partes de la historia (criterio de la ficha de Primeros pasos: tres, que no avanzan solas con VoiceOver
    /// ni con Reducir movimiento).
    static let partesDeLaHistoria = 3

    static func pasos(_ tutorial: Tutorial24) -> [Tutorial24Paso] {
        let ajustes = Tutorial24Paso(id: "\(tutorial.rawValue).ajustes", app: .yala, icono: "person.crop.circle",
                                     nombreEnTitulo: L10n.Settings.title)
        switch tutorial {
        case .registrar:
            return [
                .init(id: "registrar.mas", app: .yala, icono: "plus.circle.fill"),
                .init(id: "registrar.monto", app: .yala, icono: "number"),
                .init(id: "registrar.guardar", app: .yala, icono: "checkmark.circle.fill", nombreEnTitulo: L10n.Action.save),
            ]
        case .cuentas:
            return [
                ajustes,
                .init(id: "cuentas.entrar", app: .yala, icono: "banknote", nombreEnTitulo: L10n.Settings.accounts),
                .init(id: "cuentas.nueva", app: .yala, icono: "plus", nombreEnCuerpo: L10n.Action.save),
            ]
        case .bandeja:
            return [
                .init(id: "bandeja.abrir", app: .yala, icono: "tray.full", nombreEnTitulo: L10n.Accessibility.inbox),
                .init(id: "bandeja.revisar", app: .yala, icono: "hand.tap"),
                .init(id: "bandeja.guardar", app: .yala, icono: "checkmark.circle.fill", nombreEnTitulo: L10n.Inbox.approve),
            ]
        case .grupos:
            return [
                .init(id: "grupos.pestana", app: .yala, icono: "person.2", nombreEnTitulo: L10n.Tab.groups),
                .init(id: "grupos.nuevo", app: .yala, icono: "plus", nombreEnTitulo: L10n.Groups.newGroup),
                .init(id: "grupos.gasto", app: .yala, icono: "divide.circle"),
            ]
        case .presupuestos:
            return [
                .init(id: "presupuestos.mas", app: .yala, icono: "square.grid.2x2", nombreEnTitulo: L10n.Tab.more),
                .init(id: "presupuestos.entrar", app: .yala, icono: "chart.pie",
                      nombreEnTitulo: PlanningTab.budgets.displayName),
                .init(id: "presupuestos.nuevo", app: .yala, icono: "plus", nombreEnCuerpo: L10n.Action.save),
            ]
        case .pagos:
            return [
                .init(id: "pagos.mas", app: .yala, icono: "square.grid.2x2", nombreEnTitulo: L10n.Tab.more),
                .init(id: "pagos.entrar", app: .yala, icono: "calendar.badge.clock",
                      nombreEnTitulo: PlanningTab.scheduledPayments.displayName),
                .init(id: "pagos.nuevo", app: .yala, icono: "plus", nombreEnCuerpo: L10n.Action.save),
            ]
        case .graficas:
            return [
                .init(id: "graficas.mas", app: .yala, icono: "square.grid.2x2", nombreEnTitulo: L10n.Tab.more),
                .init(id: "graficas.entrar", app: .yala, icono: "chart.bar", nombreEnTitulo: DetailViewTab.insights.title),
                .init(id: "graficas.periodo", app: .yala, icono: "calendar"),
            ]
        case .panel:
            return [
                .init(id: "panel.configurar", app: .yala, icono: "rectangle.grid.2x2",
                      nombreEnTitulo: L10n.Panel.SectionsConfig.title),
                .init(id: "panel.secciones", app: .yala, icono: "switch.2"),
            ]
        case .categorias:
            return [
                ajustes,
                .init(id: "categorias.entrar", app: .yala, icono: "folder", nombreEnTitulo: L10n.Settings.categories,
                      nombreEnCuerpo: L10n.Settings.tags),
                .init(id: "categorias.nueva", app: .yala, icono: "plus", nombreEnCuerpo: L10n.Action.save),
            ]
        case .favoritos:
            return [
                ajustes,
                .init(id: "favoritos.entrar", app: .yala, icono: "star", nombreEnTitulo: L10n.Settings.favorites),
                .init(id: "favoritos.nuevo", app: .yala, icono: "plus", nombreEnCuerpo: L10n.Action.save),
            ]
        case .inicio:
            return [
                .init(id: "inicio.mantener", app: .pantallaDeInicio, icono: "hand.point.up.left"),
                .init(id: "inicio.agregar", app: .pantallaDeInicio, icono: "plus.square.on.square"),
                .init(id: "inicio.yala", app: .pantallaDeInicio, icono: "magnifyingglass"),
            ]
        case .correo, .applePay, .importar, .yalaIA:
            return []
        }
    }

    static func destino(_ tutorial: Tutorial24) -> Tutorial24Destino {
        switch tutorial {
        case .registrar: .hacerloAhora(.createRecord)
        case .cuentas: .hacerloAhora(.createAccount)
        case .categorias: .hacerloAhora(.createCategories)
        case .favoritos: .hacerloAhora(.createFavorites)
        case .bandeja: .guiaDePantalla(.inbox)
        case .grupos: .guiaDePantalla(.groups)
        case .presupuestos: .guiaDePantalla(.budgets)
        case .pagos: .guiaDePantalla(.scheduledPayments)
        case .graficas: .guiaDePantalla(.chartsLater)
        case .panel: .guiaDePantalla(.panelConfigure)
        case .inicio, .correo, .applePay, .importar, .yalaIA: .fueraDeYala
        }
    }
}
