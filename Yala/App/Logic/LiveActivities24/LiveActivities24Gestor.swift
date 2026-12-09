//
//  LiveActivities24Gestor.swift
//  Yala
//
//  Abre, cambia y cierra las tarjetas de Live Activities 2.4 con ActivityKit, y programa la notificación de respaldo.
//
//  **Con Live Activities apagadas en Ajustes de iOS todo sigue como hoy** (elección 7 de Jürgen): `abrir` devuelve `nil`
//  y quien llama manda su notificación de siempre, en el acto.
//
//  **Una tarjeta que nadie toca no se puede cerrar sola a los 5 minutos**: ActivityKit no la termina sin código de la
//  app, y la app está suspendida. Se abre con `staleDate` a 5 minutos (la tarjeta pasa a enseñar solo su título, sin
//  botones), la notificación de respaldo sale a los 5 minutos, y la tarjeta se retira en cuanto la app vuelve a correr
//  (`barrer`) o iOS la quita (como mucho a las 8 horas).
//

import ActivityKit
import Foundation
import SwiftData
import UserNotifications

@MainActor
enum LiveActivities24Gestor {

    /// Live Activities encendidas para Yala en Ajustes de iOS.
    static var habilitadas: Bool {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-uitest-live-activities-off") { return false }
        #endif
        return ActivityAuthorizationInfo().areActivitiesEnabled
    }

    /// Si el aviso de ese tipo saldría ahora mismo como hoy (interruptores y silencio de noche de la parte 1).
    static func permite(_ tipo: TipoAviso24, ahora: Date = .now) -> Bool {
        LiveActivities24Logica.abreTarjeta(DecidirAviso24.decidir(tipo, ajustes: Ajustes24Almacen.leer(), ahora: ahora))
    }

    /// Abre una tarjeta. `nil` si iOS no la deja (apagadas, demasiadas, la app en segundo plano sin permiso).
    @discardableResult
    static func abrir<A: ActivityAttributes>(_ atributos: A, estado: TarjetaVivaEstado, ahora: Date = .now)
        -> Activity<A>? where A.ContentState == TarjetaVivaEstado
    {
        guard habilitadas else { return nil }
        let contenido = ActivityContent(
            state: estado, staleDate: ahora.addingTimeInterval(LiveActivities24Logica.vidaSinUsar), relevanceScore: 50)
        do {
            return try Activity.request(attributes: atributos, content: contenido, pushType: nil)
        } catch {
            #if DEBUG
            print("LiveActivities24Gestor: Error abriendo la tarjeta: \(error)")
            #endif
            return nil
        }
    }

    /// Cambia el estado. Con `terminado`, la tarjeta enseña el resultado 2 minutos y se va. Una versión por tipo de
    /// tarjeta: con un genérico, el compilador no puede saber que la conformidad a `ActivityAttributes` no está aislada.
    static func actualizar(_ actividad: Activity<TarjetaApplePayAtributos>, estado: TarjetaVivaEstado,
                           terminado: Bool = false, ahora: Date = .now) async {
        await aplicar(estado, terminado: terminado, ahora: ahora,
                      cambiar: { await actividad.update($0) }, terminar: { await actividad.end($0, dismissalPolicy: $1) })
    }

    static func actualizar(_ actividad: Activity<TarjetaPagoAtributos>, estado: TarjetaVivaEstado,
                           terminado: Bool = false, ahora: Date = .now) async {
        await aplicar(estado, terminado: terminado, ahora: ahora,
                      cambiar: { await actividad.update($0) }, terminar: { await actividad.end($0, dismissalPolicy: $1) })
    }

    static func actualizar(_ actividad: Activity<TarjetaPresupuestoAtributos>, estado: TarjetaVivaEstado,
                           terminado: Bool = false, ahora: Date = .now) async {
        await aplicar(estado, terminado: terminado, ahora: ahora,
                      cambiar: { await actividad.update($0) }, terminar: { await actividad.end($0, dismissalPolicy: $1) })
    }

    static func actualizar(_ actividad: Activity<TarjetaVozAtributos>, estado: TarjetaVivaEstado,
                           terminado: Bool = false, ahora: Date = .now) async {
        await aplicar(estado, terminado: terminado, ahora: ahora,
                      cambiar: { await actividad.update($0) }, terminar: { await actividad.end($0, dismissalPolicy: $1) })
    }

    private static func aplicar(
        _ estado: TarjetaVivaEstado, terminado: Bool, ahora: Date,
        cambiar: (ActivityContent<TarjetaVivaEstado>) async -> Void,
        terminar: (ActivityContent<TarjetaVivaEstado>, ActivityUIDismissalPolicy) async -> Void
    ) async {
        if terminado {
            let contenido = ActivityContent(
                state: estado, staleDate: ahora.addingTimeInterval(LiveActivities24Logica.vidaDelResultado))
            await terminar(contenido, .after(ahora.addingTimeInterval(LiveActivities24Logica.vidaDelResultado)))
        } else {
            let contenido = ActivityContent(
                state: estado, staleDate: ahora.addingTimeInterval(LiveActivities24Logica.vidaSinUsar), relevanceScore: 50)
            await cambiar(contenido)
        }
    }

    /// Cierra en el acto (Cancelar de la voz, o una tarjeta que ya no tiene sentido).
    static func cerrar(_ actividad: Activity<TarjetaApplePayAtributos>) async {
        await actividad.end(nil, dismissalPolicy: .immediate)
    }

    static func cerrar(_ actividad: Activity<TarjetaPagoAtributos>) async {
        await actividad.end(nil, dismissalPolicy: .immediate)
    }

    static func cerrar(_ actividad: Activity<TarjetaPresupuestoAtributos>) async {
        await actividad.end(nil, dismissalPolicy: .immediate)
    }

    static func cerrar(_ actividad: Activity<TarjetaVozAtributos>) async {
        await actividad.end(nil, dismissalPolicy: .immediate)
    }

    /// Retira las tarjetas sin usar que pasaron sus 5 minutos. Lo llama la vuelta a primer plano. La voz no entra: su
    /// tarjeta la cierra la hoja de voz.
    static func barrer(ahora: Date = .now) async {
        for actividad in Activity<TarjetaApplePayAtributos>.activities
        where LiveActivities24Logica.vencida(estado: actividad.activityState == .active, staleDate: actividad.content.staleDate, ahora: ahora) {
            await cerrar(actividad)
        }
        for actividad in Activity<TarjetaPagoAtributos>.activities
        where LiveActivities24Logica.vencida(estado: actividad.activityState == .active, staleDate: actividad.content.staleDate, ahora: ahora) {
            await cerrar(actividad)
        }
        for actividad in Activity<TarjetaPresupuestoAtributos>.activities
        where LiveActivities24Logica.vencida(estado: actividad.activityState == .active, staleDate: actividad.content.staleDate, ahora: ahora) {
            await cerrar(actividad)
        }
    }
}

// MARK: - La notificación de respaldo

/// La notificación de hoy, 5 minutos después de abrir la tarjeta. Si la tarjeta se usa, se cancela. Lleva el mismo
/// identificador que la de hoy, así que la limpieza de `NotificacionesQueSeLimpian` la retira igual.
@MainActor
enum LiveActivities24Respaldo {

    static func programar(
        identificador: String, titulo: String, cuerpo: String, enlace: String?, userInfo: [String: String] = [:],
        tipo tipoDado: TipoAviso24? = nil, dentroDe segundos: TimeInterval = LiveActivities24Logica.vidaSinUsar,
        ahora: Date = .now
    ) async {
        guard !StorageModePersistence.isSignOutWipeArmed() else { return }
        let tipo = tipoDado ?? Avisos24Envio.tipo(identificador: identificador, enlace: enlace, userInfo: userInfo,
                                                  cuerpo: cuerpo)
        // Bandeja › Avisos lo guarda como hoy, aunque los avisos de iOS estén apagados.
        Avisos24Envio.guardar(tipo: tipo, id: identificador, titulo: titulo, cuerpo: cuerpo, destino: enlace)
        // Dentro del silencio de noche se corre al final y llega sin sonar (parte 1).
        guard let (fecha, interrupcion) = DecidirAviso24.programado(
            tipo, para: ahora.addingTimeInterval(segundos), ajustes: Ajustes24Almacen.leer()) else { return }
        let centro = UNUserNotificationCenter.current()
        let ajustes = await centro.notificationSettings()
        guard ajustes.authorizationStatus == .authorized || ajustes.authorizationStatus == .provisional else { return }

        let contenido = UNMutableNotificationContent()
        contenido.title = titulo
        contenido.body = cuerpo
        contenido.sound = .default
        var info = userInfo
        if let enlace { info["deepLink"] = enlace }
        if !info.isEmpty { contenido.userInfo = info }
        Avisos24Envio.aplicar(interrupcion, tipo: tipo, a: contenido)
        let espera = max(1, fecha.timeIntervalSince(ahora))
        let peticion = UNNotificationRequest(
            identifier: identificador, content: contenido,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: espera, repeats: false))
        do {
            try await centro.add(peticion)
        } catch {
            #if DEBUG
            print("LiveActivities24Respaldo: Error programando: \(error)")
            #endif
        }
    }

    /// La tarjeta se usó: la notificación ya no hace falta.
    /// Y sale de Bandeja › Avisos, donde se apuntó al abrir la tarjeta: lo que avisaba ya está resuelto.
    static func cancelar(identificador: String) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [identificador])
        Avisos24Envio.descartar(identificador)
    }
}

// MARK: - El contexto de la app

@MainActor
enum LiveActivities24Contexto {
    /// El contexto de la app si ya arrancó. Un botón de la tarjeta corre en el proceso de la app: si estaba suspendida,
    /// su contexto sigue ahí; si iOS la había cerrado, no hay y la acción espera en el App Group. Nunca se abre un
    /// segundo contenedor (ticket `applepay-shortcut-warm-launch-empty-data`).
    static var actual: ModelContext? {
        guard AppBootstrapper.shared.isInitialized else { return nil }
        // El del arranque, que se suelta en el cambio de almacén. El de los avisos de pagos solo se pone cuando esos
        // avisos se revisan, y con la app abierta podía faltar: «Guardar» esperaba al próximo pago (medido en XCUITest).
        return AppBootstrapper.shared.remoteChangeModelContext
    }
}
