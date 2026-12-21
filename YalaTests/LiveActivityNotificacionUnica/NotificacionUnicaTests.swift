//
//  NotificacionUnicaTests.swift
//  YalaTests
//
//  Una sola notificación por gasto con Apple Pay y correo del banco (2.4, decisión 3B, YAL-649). El servidor la manda con
//  el identificador de la de respaldo del teléfono; la extensión cancela la del teléfono si no salió o la reemplaza sin
//  sonar si ya salió; guardar o tocar la tarjeta de Apple Pay le dice al servidor que no la mande (decisión 4A).
//

import Foundation
import Testing
@testable import Yala

@Suite("Notificación única de Apple Pay + correo")
struct NotificacionUnicaTests {

    private let uuid = "0a1b2c3d-0000-4000-8000-00000000abcd"

    private func fuente(_ ruta: String) throws -> String {
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8)
    }

    /// El cuerpo de una función, de su firma a la primera llave que cierra en su sangría.
    private func cuerpo(_ texto: String, desde firma: String) -> String? {
        guard let inicio = texto.range(of: firma) else { return nil }
        let resto = texto[inicio.lowerBound...]
        guard let fin = resto.range(of: "\n    }\n") else { return nil }
        return String(resto[..<fin.upperBound])
    }

    // MARK: Lo puro

    @Test("la fila del servidor es el uuid del pago en minúsculas; otra referencia no tiene")
    func filaServidor() throws {
        let referencia = NotificacionesQueSeLimpian.referenciaApplePay(try #require(UUID(uuidString: uuid)))
        #expect(NotificacionUnicaApplePay.filaServidor(referencia: referencia) == uuid)
        #expect(NotificacionUnicaApplePay.filaServidor(referencia: referencia.uppercased()) == uuid)
        #expect(NotificacionUnicaApplePay.filaServidor(referencia: "siri:\(uuid)") == nil)
        #expect(NotificacionUnicaApplePay.filaServidor(referencia: "applepay:no-es-uuid") == nil)
    }

    @Test("del identificador de la notificación de respaldo sale el pago; de otra tarjeta, nada")
    func referenciaDeRespaldo() {
        let referencia = "applepay:\(uuid)"
        let respaldo = NotificacionesQueSeLimpian.identificador(referencia: referencia)
        #expect(NotificacionUnicaApplePay.referencia(deRespaldo: respaldo) == referencia)
        #expect(NotificacionUnicaApplePay.referencia(deRespaldo: respaldo.uppercased()) == referencia)
        #expect(NotificacionUnicaApplePay.referencia(deRespaldo: "liveActivities24.pago.\(uuid)") == nil)
        #expect(NotificacionUnicaApplePay.referencia(deRespaldo: "draft-siri:\(uuid)") == nil)
        #expect(NotificacionUnicaApplePay.referencia(deRespaldo: "correo:\(uuid)") == nil)
    }

    @Test("suena solo si la del teléfono seguía programada; si ya salió, o ya no estaba, la reemplaza en silencio",
          arguments: [(true, false, NotificacionUnicaApplePay.Veredicto.suena),
                      (false, true, .callada), (true, true, .callada), (false, false, .callada)])
    func decidir(pendiente: Bool, entregada: Bool, esperado: NotificacionUnicaApplePay.Veredicto) {
        #expect(NotificacionUnicaApplePay.decidir(pendiente: pendiente, entregada: entregada) == esperado)
    }

    // MARK: Paridad con la extensión y con el servidor

    @Test("la extensión decide igual que la app")
    func paridadDecidir() throws {
        let app = try fuente("Yala/App/Logic/LiveActivities24/LiveActivities24ApplePay.swift")
        let ext = try fuente("YalaNotificacionSinDuplicar/NotificationService.swift")
        let firma = "static func decidir(pendiente: Bool, entregada: Bool) -> Veredicto {"
        let enApp = try #require(cuerpo(app, desde: firma))
        let enExt = try #require(cuerpo(ext, desde: firma))
        #expect(enApp == enExt)
    }

    @Test("la extensión atiende la única ANTES que nada, cancela la programada y calla la que reemplaza")
    func extensionCableada() throws {
        let ext = try fuente("YalaNotificacionSinDuplicar/NotificationService.swift")
        let didReceive = try #require(cuerpo(ext, desde: "override func didReceive("))
        let reemplazo = try #require(didReceive.range(of: "ReemplazoEnLaExtension.respaldo(de: request.content.userInfo)"))
        let silencio = try #require(ext.range(of: "SilencioEnLaExtension.debeCallar"))
        #expect(reemplazo.lowerBound < silencio.lowerBound)
        #expect(didReceive.contains("ReemplazoEnLaExtension.preparar(respaldo: respaldo)"))
        let preparar = try #require(cuerpo(ext, desde: "static func preparar(respaldo: String"))
        #expect(preparar.contains("removePendingNotificationRequests(withIdentifiers: [respaldo])"))
        #expect(preparar.contains("getDeliveredNotifications"))
        let aplicar = try #require(cuerpo(ext, desde: "static func aplicar("))
        #expect(aplicar.contains("callado.sound = nil"))
        #expect(aplicar.contains("callado.interruptionLevel = .passive"))
        // Solo la de un pago de Apple Pay: la extensión no toca otras notificaciones.
        #expect(ext.contains("id.hasPrefix(\"draft-applepay:\")"))
        #expect(NotificacionesQueSeLimpian.identificador(referencia: "applepay:x").hasPrefix("draft-applepay:"))
    }

    @Test("el servidor manda la clave `reemplaza` con el mismo identificador y el pago en `yala.pendingId`")
    func contratoConElServidor() throws {
        let notify = try fuente("gateway/src/mail/notify.ts")
        #expect(notify.contains("reemplaza: avisoUnicoIdentificador(unico.referencia)"))
        #expect(notify.contains("return `draft-${referencia.toLowerCase()}`;"))
        #expect(notify.contains("export const AVISO_UNICO_CLAVE_PENDIENTE = \"\(NotificacionesQueSeLimpian.clavePendiente)\";"))
        #expect(notify.contains("collapseId = opciones.unico ? avisoUnicoIdentificador(opciones.unico.referencia)"))
    }

    // MARK: Decisión 4A: guardar o tocar avisa al servidor

    @Test("«Guardar» de la tarjeta de Apple Pay avisa al servidor, junto a cancelar la del teléfono")
    func guardarAvisa() throws {
        let app = try fuente("Yala/App/Logic/LiveActivities24/LiveActivities24ApplePay.swift")
        let guardar = try #require(cuerpo(app, desde: "static func guardar(referencia: String) async {"))
        let cancela = try #require(guardar.range(of: "LiveActivities24Respaldo.cancelar("))
        let avisa = try #require(guardar.range(of: "avisarUsada(referencia: referencia, resultado: \"guardado\")"))
        // Antes de cualquier `return`: sin almacén o sin datos, el servidor también tiene que enterarse.
        #expect(cancela.lowerBound < avisa.lowerBound)
        let primerReturn = guardar.range(of: "return")?.lowerBound ?? guardar.endIndex
        #expect(avisa.lowerBound < primerReturn)
        let avisar = try #require(cuerpo(app, desde: "static func avisarUsada(referencia: String, resultado: String) {"))
        #expect(avisar.contains(".avisarTarjetaCorreo("))
        #expect(avisar.contains(".usada, [\"draftId\": draftId, \"resultado\": resultado]"))
    }

    @Test("tocar la tarjeta (el puente) avisa al servidor con «editado», también a la gemela")
    func puenteAvisa() throws {
        let puente = try fuente("Yala/App/Logic/LiveActivities24/LiveActivities24Puente.swift")
        let cerrarSolo = try #require(cuerpo(puente, desde: "private static func cerrarSolo(respaldo: String) {"))
        #expect(cerrarSolo.contains("LiveActivities24ApplePay.alTocar(respaldo: respaldo)"))
        let app = try fuente("Yala/App/Logic/LiveActivities24/LiveActivities24ApplePay.swift")
        let alTocar = try #require(cuerpo(app, desde: "static func alTocar(respaldo: String) {"))
        #expect(alTocar.contains("avisarUsada(referencia: referencia, resultado: \"editado\")"))
    }
}
