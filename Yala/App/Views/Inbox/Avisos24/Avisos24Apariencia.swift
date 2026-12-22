//
//  Avisos24Apariencia.swift
//  Yala
//
//  Cómo se ve cada aviso de Bandeja › Avisos: su ícono y los tonos de su nivel. Los tres niveles de la maqueta se
//  mapean a tokens que ya existen (sin hex nuevos): Acción al acento del tema, Saber al naranja oscuro de los
//  favoritos sobre el fondo de aviso, Registro al gris del sistema.
//

import SwiftUI

extension TipoAviso24 {
    var icono24: String {
        switch self {
        case .captura, .banco: "tray.and.arrow.down.fill"
        case .pagoAutomatico, .pagoGuardado, .pagoNoAprobado: "arrow.triangle.2.circlepath"
        case .venceHoy, .vencido, .venceProximo, .resumenPagos: "calendar.badge.clock"
        case .tarjeta: "creditcard.fill"
        case .presupuestoSuperado, .presupuestoParcial, .grupoPresupuesto, .presupuestoAPunto, .presupuestoRitmoAlto,
             .presupuestoBuenaRacha: "chart.pie.fill"
        case .grupoTeToca, .grupoActividad, .grupoAprobado: "person.3.fill"
        case .grupoSolicitud: "person.badge.plus"
        case .grupoTePagaron: "arrow.down.circle.fill"
        case .deuda: "hourglass"
        case .prestamoPersona: "person.fill"
        case .pruebaPro: "sparkles"
        case .errorAtajo: "exclamationmark.triangle.fill"
        case .informe: "chart.bar.fill"
        case .recordatorio, .recordatorioLibre: "bell.fill"
        case .otro: "bell.fill"
        }
    }
}

extension NivelAviso24 {
    func tinta(_ theme: YalaTheme) -> Color {
        switch self {
        case .accion: theme.accentText
        case .saber: DS.FormAction.favorite
        case .registro: Color(uiColor: .secondaryLabel)
        }
    }

    func fondo(_ theme: YalaTheme) -> Color {
        switch self {
        case .accion: theme.accent.opacity(0.14)
        case .saber: DS.Semantic.warningBackground
        case .registro: DS.Semantic.neutralBackground
        }
    }

    var nombre: String {
        switch self {
        case .accion: Avisos24Text.Bandeja.nivelAccion
        case .saber: Avisos24Text.Bandeja.nivelSaber
        case .registro: Avisos24Text.Bandeja.nivelRegistro
        }
    }
}
