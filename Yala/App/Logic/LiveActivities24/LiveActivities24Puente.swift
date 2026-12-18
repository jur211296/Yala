//
//  LiveActivities24Puente.swift
//  Yala
//
//  Lo que hacen los botones de las tarjetas. Los `LiveActivityIntent` se compilan en la app y en la extensión de widgets,
//  pero iOS los ejecuta en el proceso de la app: esta versión es la de la app. La de la extensión
//  (`YalaWidgets/LiveActivities24/LiveActivities24Puente.swift`) no hace nada.
//

import ActivityKit
import Foundation
import UserNotifications

@MainActor
enum LiveActivities24Puente {

    static func atender(_ accion: TarjetaVivaAccion, referencia: String) async {
        switch accion {
        case .abrir: break
        case .guardarApplePay: await LiveActivities24ApplePay.guardar(referencia: referencia)
        case .deshacerApplePay: await LiveActivities24ApplePay.deshacer(referencia: referencia)
        case .guardarCorreo: await LiveActivities24Correo.guardar(referencia: referencia)
        case .marcarPagado: await LiveActivities24Pago.marcarPagado(referencia: referencia)
        case .deshacerPago: await LiveActivities24Pago.deshacer(referencia: referencia)
        case .vozListo: LiveActivities24Voz.shared.pedirListo()
        case .vozCancelar: LiveActivities24Voz.shared.pedirCancelar()
        case .vozSeguir: LiveActivities24Voz.shared.pedirSeguir()
        }
    }

    /// Tocar una tarjeta (o «Editar», «Completar», «Elegir cuenta») la usa: el aviso de respaldo ya no sale y la tarjeta
    /// se retira, porque la persona ya está en Yala con eso delante.
    static func alTocar(respaldo: String) {
        LiveActivities24Respaldo.cancelar(identificador: respaldo)
        LiveActivities24Correo.alTocar(respaldo: respaldo)
        Task { @MainActor in
            for actividad in Activity<TarjetaApplePayAtributos>.activities
            where NotificacionesQueSeLimpian.identificador(referencia: actividad.attributes.referencia) == respaldo {
                await LiveActivities24Gestor.cerrar(actividad)
            }
            for actividad in Activity<TarjetaPagoAtributos>.activities
            where "liveActivities24.pago." + actividad.attributes.pagoID == respaldo {
                await LiveActivities24Gestor.cerrar(actividad)
            }
            for actividad in Activity<TarjetaPresupuestoAtributos>.activities
            where "liveActivities24.presupuesto.\(actividad.attributes.presupuestoID.lowercased()).\(actividad.attributes.umbral)"
                == respaldo {
                await LiveActivities24Gestor.cerrar(actividad)
            }
        }
    }
}
