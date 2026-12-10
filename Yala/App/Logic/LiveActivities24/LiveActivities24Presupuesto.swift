//
//  LiveActivities24Presupuesto.swift
//  Yala
//
//  La tarjeta del presupuesto al cruzar un umbral: nombre, el porcentaje grande, «S/ X de S/ Y» y una barra que se
//  llena (verde; naranja desde el 90 %; rosa al pasarse). Sin botones: tocarla abre ese presupuesto. Sale una vez por
//  umbral, con el más alto que se cruzó y el mismo cálculo que la alerta de hoy (`BudgetAlertService`), que la llama
//  justo antes de mandar su notificación.
//

import ActivityKit
import Foundation
import UIKit

@MainActor
enum LiveActivities24Presupuesto {

    struct Datos: Equatable {
        var presupuestoID: UUID
        var nombre: String
        var umbral: Int
        var gastado: Double
        var limite: Double
        var divisa: String
        /// La parte de lo gastado que salió de una tasa aproximada (`BudgetsViewModel.calculateSpendingChecked`): la marca
        /// «≈» de lo gastado y de lo que queda, como la fila de Presupuestos.
        var magnitudDudosa: Double = 0
        /// La parte del límite que salió de una tasa aproximada (`LimiteDelPresupuesto.Resultado.magnitudAproximada`):
        /// la marca «≈» del límite y su parte en la de lo que queda, como `BudgetSummary.limitIsApproximate` y la fila.
        var magnitudDudosaDelLimite: Double = 0
    }

    static func porcentaje(_ datos: Datos) -> Double {
        datos.limite > 0 ? datos.gastado / datos.limite * 100 : 0
    }

    static func estado(_ datos: Datos) -> TarjetaVivaEstado {
        typealias T = LiveActivities24Texto
        let pct = porcentaje(datos)
        // Lo que queda y pasarse, con la regla de la fila de Presupuestos (medio céntimo de holgura).
        let resto = BudgetRemainingLogic.remaining(limit: datos.limite, spent: datos.gastado)
        let pasado = BudgetRemainingLogic.isOver(limit: datos.limite, spent: datos.gastado)
        let marcas = BudgetsViewModel.rowApproximateMarks(
            limit: datos.limite, spent: datos.gastado, approximateMagnitude: datos.magnitudDudosa,
            limitApproximateMagnitude: datos.magnitudDudosaDelLimite)
        let tramo = LiveActivities24Logica.tramo(porcentaje: pct, pasado: pasado)
        let cifra = "\(Int(pct.rounded(.down))) %"
        let gastado = YalaFormatterStatic.currency(value: datos.gastado, currencyCode: datos.divisa,
                                                   isEstimate: marcas.spent)
        let limite = YalaFormatterStatic.currency(
            value: datos.limite, currencyCode: datos.divisa,
            isEstimate: ApproximateMarkThreshold.marks(approximate: datos.magnitudDudosaDelLimite, total: datos.limite))
        let restoTexto = YalaFormatterStatic.currency(value: abs(resto), currencyCode: datos.divisa,
                                                  isEstimate: marcas.remaining)
        let detalle = pasado
            ? T.Presupuesto.detalleEncima(gastado, limite, encima: restoTexto)
            : T.Presupuesto.detalle(gastado, limite, quedan: restoTexto)
        let titulo = T.Presupuesto.titulo(umbral: datos.umbral, nombre: datos.nombre)
        let enlace = LiveActivities24Enlaces.url(
            destino: BudgetAlertRouting.deepLink(for: datos.presupuestoID), respaldo: identificadorRespaldo(datos))?
            .absoluteString ?? "\(WidgetURLHelper.urlScheme)://budgets"
        // Nada negativo en la pantalla bloqueada: el tono es «saber» también al pasarse; el rosa lo pone la barra.
        let tono: TarjetaVivaTono = tramo == .bien ? .hecho : .saber
        return TarjetaVivaEstado(
            cabecera: T.Cabecera.presupuesto, icono: "chart.pie.fill", tono: tono, titulo: titulo, cifra: cifra,
            detalle: detalle, pildoras: [], botones: [], compacto: cifra, terminado: false,
            progreso: LiveActivities24Logica.progreso(porcentaje: pct), tramo: tramo, relojDesde: nil, relojPausado: nil,
            enlace: enlace, resumenAccesible: [titulo, cifra, detalle].joined(separator: ", "))
    }

    static func identificadorRespaldo(_ datos: Datos) -> String {
        "liveActivities24.presupuesto.\(datos.presupuestoID.uuidString.lowercased()).\(datos.umbral)"
    }

    /// Abre la tarjeta y programa la alerta de hoy como respaldo. Devuelve si la abrió: si no, la alerta sale como hoy.
    /// Una tarjeta de presupuesto no tiene botones que «usar», así que el respaldo solo se cancela si la persona la toca
    /// (abre Yala y la app la retira en `barrer`).
    static func abrir(_ datos: Datos, titulo: String, cuerpo: String) async -> Bool {
        let enlace = BudgetAlertRouting.deepLink(for: datos.presupuestoID)
        let tipo = Avisos24Envio.tipo(identificador: nil, enlace: enlace, userInfo: [:], cuerpo: cuerpo)
        guard LiveActivities24Gestor.permite(tipo) else { return false }
        // Una sola tarjeta por presupuesto: la del umbral nuevo sustituye a la del anterior.
        for vieja in Activity<TarjetaPresupuestoAtributos>.activities
        where vieja.attributes.presupuestoID == datos.presupuestoID.uuidString {
            await LiveActivities24Gestor.cerrar(vieja)
        }
        // La barra se llena al aparecer: la tarjeta nace vacía y se actualiza al momento, y iOS anima el cambio. Con
        // «Reducir movimiento», nace llena.
        let completo = estado(datos)
        var inicial = completo
        if !UIAccessibility.isReduceMotionEnabled { inicial.progreso = 0 }
        guard let actividad = LiveActivities24Gestor.abrir(
            TarjetaPresupuestoAtributos(presupuestoID: datos.presupuestoID.uuidString, umbral: datos.umbral),
            estado: inicial) else { return false }
        if inicial != completo { await LiveActivities24Gestor.actualizar(actividad, estado: completo) }
        await LiveActivities24Respaldo.programar(
            identificador: identificadorRespaldo(datos), titulo: titulo, cuerpo: cuerpo, enlace: enlace, tipo: tipo)
        return true
    }
}
