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
        let ahora = Date()
        guard let llegada = NotificacionSinDuplicar.llegada(dePush: request.content.userInfo, ahora: ahora),
              let carpeta = ResumenBandejaAlmacen.carpetaURL(appGroup: WidgetURLHelper.appGroupIdentifier) else {
            contentHandler(request.content)
            return
        }
        let veredicto = NotificacionSinDuplicar.decidir(
            llegada, resumen: ResumenBandejaAlmacen.leerResumen(en: carpeta),
            predicciones: ResumenBandejaAlmacen.leerPredicciones(en: carpeta, ahora: ahora))
        guard case .unido(let clave) = veredicto,
              let contenido = request.content.mutableCopy() as? UNMutableNotificationContent else {
            contentHandler(request.content)
            return
        }
        let texto = NotificacionSinDuplicar.textoDeUnion(llegada, bundle: Bundle(for: NotificationService.self))
        contenido.title = texto.titulo
        contenido.body = texto.cuerpo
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
