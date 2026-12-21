//
//  NotificationService.swift
//  YalaNotificacionSinDuplicar
//
//  Notificación sin duplicar (2.3): la extensión que mira el push del correo del banco antes de enseñarlo. Si el mismo
//  gasto ya está en la Bandeja por Apple Pay o por el aviso del banco, cambia el texto a «También te llegó por correo el
//  gasto de S/ 69.00 en Benino, ya está unido». Si no calza, o algo falla, el aviso sale tal cual llegó.
//
//  Lo que decide vive en la app (`NotificacionSinDuplicar`, con el emparejador `InboxMatchLogic` compartido); aquí solo se
//  lee el resumen del App Group y se escribe el texto. No guarda ni registra el importe ni el comercio: llegan en el push
//  y se quedan en él. Esconder el aviso entero exige un permiso que Apple da caso por caso
//  (`docs/apple-filtrado-notificaciones/`); sin él, cambiar el texto es lo que se puede.
//

import Foundation
import UserNotifications

final class NotificationService: UNNotificationServiceExtension {

    private var contentHandler: ((UNNotificationContent) -> Void)?
    private var original: UNNotificationContent?

    override func didReceive(
        _ request: UNNotificationRequest, withContentHandler contentHandler: @escaping (UNNotificationContent) -> Void
    ) {
        self.contentHandler = contentHandler
        original = request.content
        // La notificación única de Apple Pay + correo (2.4, decisión 3B): antes que nada, la de respaldo del teléfono.
        guard let respaldo = ReemplazoEnLaExtension.respaldo(de: request.content.userInfo) else {
            atender(request.content, contentHandler: contentHandler)
            return
        }
        ReemplazoEnLaExtension.preparar(respaldo: respaldo) { [weak self] veredicto in
            let contenido = ReemplazoEnLaExtension.aplicar(veredicto, a: request.content)
            self?.original = contenido
            self?.atender(contenido, contentHandler: contentHandler)
        }
    }

    private func atender(
        _ llega: UNNotificationContent, contentHandler: @escaping (UNNotificationContent) -> Void
    ) {
        let ahora = Date()
        // Horas de silencio (2.4): un push de Grupos que llega de noche, o con los avisos de Yala apagados, entra sin
        // sonar. Un push no se puede aplazar; se baja a pasivo y queda en el Centro de Notificaciones.
        if SilencioEnLaExtension.debeCallar(userInfo: llega.userInfo, ahora: ahora),
           let callado = llega.mutableCopy() as? UNMutableNotificationContent {
            callado.interruptionLevel = .passive
            callado.sound = nil
            FichaEnLaExtension.poner(en: callado, ahora: ahora)
            original = callado
            contentHandler(callado)
            return
        }
        guard let llegada = NotificacionSinDuplicar.llegada(dePush: llega.userInfo, ahora: ahora),
              let carpeta = ResumenBandejaAlmacen.carpetaURL(appGroup: WidgetURLHelper.appGroupIdentifier) else {
            contentHandler(FichaEnLaExtension.conFicha(llega, ahora: ahora))
            return
        }
        let veredicto = NotificacionSinDuplicar.decidir(
            llegada, resumen: ResumenBandejaAlmacen.leerResumen(en: carpeta),
            predicciones: ResumenBandejaAlmacen.leerPredicciones(en: carpeta, ahora: ahora))
        guard case .unido(let clave) = veredicto,
              let contenido = llega.mutableCopy() as? UNMutableNotificationContent else {
            contentHandler(FichaEnLaExtension.conFicha(llega, ahora: ahora))
            return
        }
        let texto = NotificacionSinDuplicar.textoDeUnion(llegada, bundle: Bundle(for: NotificationService.self))
        contenido.title = texto.titulo
        contenido.body = texto.cuerpo
        // Ya está unido a otro gasto de la Bandeja: no hay nada que aprobar desde aquí.
        FichaEnLaExtension.quitar(de: contenido)
        if let prediccion = NotificacionSinDuplicar.prediccion(llegada, clave: clave, ahora: ahora) {
            ResumenBandejaAlmacen.apuntarPrediccion(prediccion, en: carpeta, ahora: ahora)
        }
        contentHandler(contenido)
    }

    /// iOS corta la extensión: el aviso sale como llegó.
    override func serviceExtensionTimeWillExpire() {
        if let contentHandler, let original {
            contentHandler(original)
        }
    }
}

/// La notificación única de un gasto que llegó por Apple Pay y por el correo del banco (2.4, decisión 3B, YAL-649). El
/// servidor la manda con el MISMO identificador que la de respaldo que el teléfono programó al abrir la tarjeta de Apple Pay
/// (`yala.reemplaza`, que es también su `apns-collapse-id`). Si la del teléfono aún no salió, se cancela y suena esta; si ya
/// salió, esta la reemplaza en el sitio sin volver a sonar. Copia de `NotificacionUnicaApplePay.decidir` de la app: la
/// extensión no comparte ese fichero, y `NotificacionUnicaTests` comprueba que las dos dicen lo mismo.
enum ReemplazoEnLaExtension {
    enum Veredicto: Equatable {
        case suena
        case callada
    }

    static func decidir(pendiente: Bool, entregada: Bool) -> Veredicto {
        if entregada { return .callada }
        return pendiente ? .suena : .callada
    }

    /// El identificador de la notificación de respaldo que reemplaza, o `nil` si no es la notificación única.
    static func respaldo(de userInfo: [AnyHashable: Any]) -> String? {
        guard let yala = userInfo["yala"] as? [AnyHashable: Any], let id = yala["reemplaza"] as? String,
              id.hasPrefix("draft-applepay:") else { return nil }
        return id
    }

    /// Mira si la del teléfono sigue programada o ya salió, y la cancela si sigue programada.
    static func preparar(respaldo: String, listo: @escaping (Veredicto) -> Void) {
        let centro = UNUserNotificationCenter.current()
        centro.getPendingNotificationRequests { pendientes in
            let pendiente = pendientes.contains { $0.identifier == respaldo }
            centro.removePendingNotificationRequests(withIdentifiers: [respaldo])
            centro.getDeliveredNotifications { entregadas in
                let entregada = entregadas.contains { $0.request.identifier == respaldo }
                listo(decidir(pendiente: pendiente, entregada: entregada))
            }
        }
    }

    static func aplicar(_ veredicto: Veredicto, a contenido: UNNotificationContent) -> UNNotificationContent {
        guard veredicto == .callada, let callado = contenido.mutableCopy() as? UNMutableNotificationContent else {
            return contenido
        }
        callado.sound = nil
        callado.interruptionLevel = .passive
        return callado
    }
}

/// La ficha del aviso de un gasto del correo, para la pulsación larga (2.4, card YAL-561). Lo que decide está en
/// `FichaCorreoBanco`, compartido con la app.
enum FichaEnLaExtension {
    static func conFicha(_ original: UNNotificationContent, ahora: Date) -> UNNotificationContent {
        guard original.categoryIdentifier == Avisos24AprobarBotones.categoriaCorreoBanco,
              let contenido = original.mutableCopy() as? UNMutableNotificationContent else { return original }
        poner(en: contenido, ahora: ahora)
        return contenido
    }

    /// Pone la ficha. Sin ficha posible quita la categoría: el aviso se ve como antes, sin vista propia ni botones.
    static func poner(en contenido: UNMutableNotificationContent, ahora: Date,
                      defaults: UserDefaults? = UserDefaults(suiteName: WidgetURLHelper.appGroupIdentifier)) {
        guard contenido.categoryIdentifier == Avisos24AprobarBotones.categoriaCorreoBanco else { return }
        guard let ficha = FichaCorreoBanco.ficha(
            userInfo: contenido.userInfo, opciones: FichaCorreoBancoAlmacen.leer(en: defaults), ahora: ahora)?.comoTexto()
        else {
            quitar(de: contenido)
            return
        }
        contenido.userInfo[Avisos24AprobarFicha.claveUserInfo] = ficha
    }

    static func quitar(de contenido: UNMutableNotificationContent) {
        guard contenido.categoryIdentifier == Avisos24AprobarBotones.categoriaCorreoBanco else { return }
        contenido.categoryIdentifier = ""
    }
}

/// El horario de silencio leído del App Group con las claves de la app (`Ajustes24Almacen`). Copia mínima a propósito: la
/// extensión no comparte ficheros con `Yala/App/Logic/Avisos24` sin tocar el proyecto. `Avisos24ExtensionParidadTests`
/// compara las claves y la regla con las de la app.
enum SilencioEnLaExtension {
    static let claveGeneral = "avisos24.general"
    static let claveSilencioEncendido = "avisos24.silencio.encendido"
    static let claveSilencioDesde = "avisos24.silencio.desde"
    static let claveSilencioHasta = "avisos24.silencio.hasta"

    /// Solo los push de Grupos: los del banco no llegan de noche por diseño y ya tienen su texto.
    static func esDeGrupos(_ userInfo: [AnyHashable: Any]) -> Bool {
        (userInfo["deepLink"] as? String)?.hasPrefix("groups") == true || userInfo["yala"] != nil
    }

    static func debeCallar(userInfo: [AnyHashable: Any], ahora: Date,
                           defaults: UserDefaults? = UserDefaults(suiteName: WidgetURLHelper.appGroupIdentifier),
                           calendar: Calendar = .current) -> Bool {
        guard esDeGrupos(userInfo), let d = defaults else { return false }
        if d.object(forKey: claveGeneral) != nil, !d.bool(forKey: claveGeneral) { return true }
        let encendido = d.object(forKey: claveSilencioEncendido) == nil ? true : d.bool(forKey: claveSilencioEncendido)
        guard encendido else { return false }
        let desde = d.object(forKey: claveSilencioDesde) == nil ? 22 * 60 : d.integer(forKey: claveSilencioDesde)
        let hasta = d.object(forKey: claveSilencioHasta) == nil ? 7 * 60 : d.integer(forKey: claveSilencioHasta)
        let c = calendar.dateComponents([.hour, .minute], from: ahora)
        let minuto = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        return contiene(minuto: minuto, desde: desde, hasta: hasta)
    }

    static func contiene(minuto: Int, desde: Int, hasta: Int) -> Bool {
        if desde == hasta { return false }
        return desde < hasta ? (minuto >= desde && minuto < hasta) : (minuto >= desde || minuto < hasta)
    }
}
