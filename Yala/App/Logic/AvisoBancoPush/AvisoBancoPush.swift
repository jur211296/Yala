//
//  AvisoBancoPush.swift
//  Yala
//
//  La notificación del aviso del banco (2.3, aviso-banco-push): cuándo se registra el token, qué trae el push y cómo el
//  toque llega al borrador.
//
//  - El token se sube con Grupos encendido **o** con el reenvío del banco configurado (`BankEmailSetupStore`): antes,
//    quien solo usaba el reenvío nunca registraba el suyo y el gateway no tenía a quién avisar.
//  - El push trae el id del borrador del SERVIDOR (`mailDraftId`). El borrador local se crea con otra identidad, así que
//    al crearlo se apunta la pareja (`Localizador`) y el toque abre ese.
//  - Tocar la notificación con el borrador sin crear (la app estaba cerrada) apunta la petición (`Apertura`); la Bandeja
//    la consume cuando el borrador existe.
//

import Foundation

nonisolated enum AvisoBancoPush {

    /// El `kind` del push del aviso del banco (contrato con `gateway/src/mail/notify.ts`).
    static let kind = "bank-mail"
    /// El prefijo del enlace de la notificación (`inbox/mail/<id>`).
    static let deepLinkPrefix = "inbox/mail/"

    /// ¿Se sube el token de este teléfono? Grupos o el reenvío del banco; lo demás (sesión, permisos) lo mira quien llama.
    static func registraToken(gruposEncendido: Bool, reenvioConfigurado: Bool) -> Bool {
        gruposEncendido || reenvioConfigurado
    }

    /// El id del borrador del servidor de un enlace `inbox/mail/<id>`, o `nil` si el enlace es otro.
    static func mailDraftID(fromDeepLink link: String) -> String? {
        guard link.hasPrefix(deepLinkPrefix) else { return nil }
        let id = String(link.dropFirst(deepLinkPrefix.count))
        return isDraftID(id) ? id : nil
    }

    /// El id del borrador que trae un push del aviso del banco, o `nil` si el push es otro.
    static func mailDraftID(fromPush userInfo: [AnyHashable: Any]) -> String? {
        guard let yala = userInfo["yala"] as? [AnyHashable: Any], yala["kind"] as? String == kind,
              let id = yala["mailDraftId"] as? String, isDraftID(id) else { return nil }
        return id
    }

    /// Los ids de la cola del gateway son UUID (`crypto.randomUUID`).
    static func isDraftID(_ id: String) -> Bool { UUID(uuidString: id) != nil }

    // MARK: - Quién trae la cola

    /// Desde dónde se pregunta a la cola del correo.
    enum OrigenDeLaPregunta: Equatable, Sendable {
        /// El aviso despertó a la app en segundo plano: nadie la está mirando.
        case avisoEnSegundoPlano
        /// Se tocó la notificación: la Bandeja está delante, buscando ese movimiento.
        case toqueDelAviso
        /// La app vuelve a primer plano o ya está delante.
        case primerPlano
    }

    /// ¿Trae este teléfono la cola desde ahí? Solo donde alguien mira (ticket
    /// `2026-12-07-movimiento-banco-perdido-bandeja`). Traer la cola es confirmarla, y el gateway borra lo confirmado
    /// (`ackDrafts`). Un teléfono que el aviso despierta en segundo plano tiene unos segundos antes de que iOS lo suspenda,
    /// y el borrador puede no llegar a subir a la nube. Entonces los demás teléfonos de la cuenta no lo ven nunca: ni en la
    /// cola, ya vacía, ni en la nube. Medido el 7-dic-2026 en producción con un gasto de 10,68 USD. Sin traerla, el
    /// movimiento sigue en la cola hasta que lo trae el teléfono donde se toca o se abre la app, que es el que lo enseña.
    static func traeLaCola(desde origen: OrigenDeLaPregunta) -> Bool {
        origen != .avisoEnSegundoPlano
    }

    // MARK: - Localizador: id del servidor → borrador local

    enum Localizador {
        static let key = "avisoBanco.localizador"
        static let limite = 200

        /// Apunta que el borrador del servidor `mailDraftID` se creó aquí con este instante de creación.
        static func apuntar(mailDraftID: String, createdAt: Date, defaults: UserDefaults = .standard) {
            var mapa = defaults.dictionary(forKey: key) as? [String: Double] ?? [:]
            // La referencia nativa de `Date`: pasar por 1970 suma un desplazamiento y pierde el último bit (medido).
            mapa[mailDraftID.lowercased()] = createdAt.timeIntervalSinceReferenceDate
            if mapa.count > limite {
                for viejo in mapa.sorted(by: { $0.value < $1.value }).prefix(mapa.count - limite) { mapa.removeValue(forKey: viejo.key) }
            }
            defaults.set(mapa, forKey: key)
        }

        /// El instante de creación del borrador local que salió de `mailDraftID`, si se creó aquí.
        static func createdAt(mailDraftID: String, defaults: UserDefaults = .standard) -> Date? {
            let mapa = defaults.dictionary(forKey: key) as? [String: Double] ?? [:]
            return mapa[mailDraftID.lowercased()].map(Date.init(timeIntervalSinceReferenceDate:))
        }
    }

    // MARK: - Permiso

    /// ¿Se le explica a la persona para qué queremos avisarle y se pide el permiso? Solo si iOS aún no preguntó: con el
    /// permiso dado no hace falta, y con él denegado el sistema ya no vuelve a preguntar.
    static func pidePermiso(estado: EstadoPermiso) -> Bool { estado == .sinPreguntar }

    enum EstadoPermiso: Equatable, Sendable {
        case sinPreguntar
        case concedido
        case denegado
    }
}

/// La petición de abrir un borrador del aviso del banco al tocar su notificación. Vive en memoria: un toque es de esta
/// apertura de la app. La pone `NotificationService.routeTap` y la consume la Bandeja cuando el borrador ya existe.
@MainActor
@Observable
final class AvisoBancoApertura {
    static let shared = AvisoBancoApertura()

    /// El borrador del servidor que hay que abrir, o `nil`.
    private(set) var pendiente: String?

    func pedir(mailDraftID: String) { pendiente = mailDraftID }

    /// La Bandeja la toma cuando encontró el borrador (o se rinde): no vuelve a abrirse sola.
    func consumir() { pendiente = nil }
}
