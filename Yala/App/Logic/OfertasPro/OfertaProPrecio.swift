//
//  OfertaProPrecio.swift
//  Yala
//
//  El precio rebajado de una campaña de Yala Pro (YAL-42), leído de StoreKit y ya sin StoreKit: con él la banda, el plan,
//  «Hoy pagas» y el aviso del Panel dicen lo mismo que cobrará Apple.
//

import Foundation
import StoreKit

nonisolated struct OfertaProPrecio: Equatable, Sendable {
    /// Con qué se le pide a Apple la rebaja.
    enum Via: Equatable, Sendable {
        /// Oferta de recuperación: Apple dice que le toca y no lleva firma.
        case recuperacion(offerID: String)
        /// Oferta promocional: la firma el gateway al tocar comprar.
        case promocional(offerID: String)
    }

    enum Modo: Equatable, Sendable {
        /// Un solo cobro por todo el tiempo de la oferta.
        case pagoUnico
        /// Un cobro rebajado en cada renovación mientras dure.
        case cadaPeriodo
        case gratis
    }

    enum Unidad: Equatable, Sendable { case dia, semana, mes, ano }

    let productID: String
    let esAnual: Bool
    let via: Via
    /// «$19.99». Con `cadaPeriodo`, lo que se cobra cada vez.
    let precio: String
    /// «$29.99»: a cuánto renueva después.
    let precioNormal: String
    let modo: Modo
    let unidad: Unidad
    /// Cuántas unidades dura cada periodo, y cuántos periodos dura la oferta.
    let porPeriodo: Int
    let periodos: Int

    /// Cuánto dura la oferta entera, en `unidad`.
    var duracion: Int { max(1, porPeriodo) * max(1, periodos) }

    /// Un año pagado de una vez: «el primer año».
    var esPrimerAno: Bool {
        guard modo != .gratis else { return false }
        if unidad == .ano { return duracion == 1 }
        return unidad == .mes && duracion == 12 && modo == .pagoUnico
    }

    /// Cuándo acaba la oferta y se vuelve a pagar el precio normal, si empieza en `fecha`.
    func termina(desde fecha: Date, calendario: Calendar = .current) -> Date? {
        switch unidad {
        case .dia: return calendario.date(byAdding: .day, value: duracion, to: fecha)
        case .semana: return calendario.date(byAdding: .day, value: duracion * 7, to: fecha)
        case .mes: return calendario.date(byAdding: .month, value: duracion, to: fecha)
        case .ano: return calendario.date(byAdding: .year, value: duracion, to: fecha)
        }
    }
}

extension OfertaProPrecio {
    /// `nil` si Apple trae una forma de pago o un periodo que esta versión no sabe contar: antes sin oferta que mal dicha.
    init?(_ oferta: Product.SubscriptionOffer, via: Via, de producto: Product, esAnual: Bool) {
        let modo: Modo
        switch oferta.paymentMode {
        case .payUpFront: modo = .pagoUnico
        case .payAsYouGo: modo = .cadaPeriodo
        case .freeTrial: modo = .gratis
        default: return nil
        }
        let unidad: Unidad
        switch oferta.period.unit {
        case .day: unidad = .dia
        case .week: unidad = .semana
        case .month: unidad = .mes
        case .year: unidad = .ano
        @unknown default: return nil
        }
        self.init(productID: producto.id, esAnual: esAnual, via: via, precio: oferta.displayPrice,
                  precioNormal: producto.displayPrice, modo: modo, unidad: unidad,
                  porPeriodo: oferta.period.value, periodos: oferta.periodCount)
    }
}

/// Una campaña que le toca a esta persona ahora, con su precio de verdad.
struct OfertaProVisible: Equatable {
    let campana: ProCampaign
    let publico: ProCampaignLogic.Publico
    let precio: OfertaProPrecio
    /// El último día de la campaña.
    let hasta: Date
}
