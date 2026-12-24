//
//  DobleAvisoCorreoAntesApplePayTests.swift
//  YalaTests
//
//  El correo del banco llegó antes que el registro de Apple Pay y sonaban dos avisos del mismo gasto (YAL-661). El servidor
//  contesta `retirada_por_correo` y el aviso del teléfono se APLAZA a 10 minutos de abrirse la tarjeta. Lo que fija:
//   - el aviso del correo (5 a 6 minutos) lo encuentra programado y suena él, una vez; si no llega, suena el del teléfono;
//   - gana igual si la respuesta llega antes, mientras o después de programarlo, y repetirla no lo vuelve a correr;
//   - no revive uno que ya salió ni el de un gasto ya resuelto;
//   - sin la respuesta, todo como hoy: 5 minutos, una vez.
//

import Foundation
import Testing
import UserNotifications
@testable import Yala

/// Las notificaciones programadas, con su hora. Nada llega a iOS.
@MainActor
private final class CentroFalso: CentroDeRespaldos {
    struct Programada {
        let contenido: UNNotificationContent
        let fecha: Date
    }

    var ahora: Date
    private(set) var programadas: [String: Programada] = [:]
    private(set) var vecesProgramada = 0
    /// Lo que pasa mientras iOS contesta si hay permiso, o justo antes de que guarde la petición.
    var alPedirPermiso: (() async -> Void)?
    var alProgramar: (() async -> Void)?

    init(ahora: Date) { self.ahora = ahora }

    func autorizado() async -> Bool {
        await alPedirPermiso?()
        return true
    }

    func pendiente(_ identificador: String) async -> UNNotificationContent? { programadas[identificador]?.contenido }

    func programar(_ peticion: UNNotificationRequest) async throws {
        await alProgramar?()
        vecesProgramada += 1
        let espera = (peticion.trigger as? UNTimeIntervalNotificationTrigger)?.timeInterval ?? 0
        programadas[peticion.identifier] = Programada(contenido: peticion.content, fecha: ahora.addingTimeInterval(espera))
    }

    func quitarPendiente(_ identificador: String) { programadas[identificador] = nil }

    /// Pasa el tiempo: lo que venció ya salió.
    func avanzar(a fecha: Date) -> [Programada] {
        ahora = fecha
        let salieron = programadas.filter { $0.value.fecha <= fecha }
        for id in salieron.keys { programadas[id] = nil }
        return Array(salieron.values)
    }
}

private final class RespuestaFija: SyncHTTPSession, @unchecked Sendable {
    let cuerpo: String
    init(_ cuerpo: String) { self.cuerpo = cuerpo }

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        guard let url = request.url,
              let respuesta = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil) else {
            throw URLError(.badURL)
        }
        return (Data(cuerpo.utf8), respuesta)
    }
}

@Suite("El correo llega antes que Apple Pay: suena uno", .serialized)
@MainActor
struct DobleAvisoCorreoAntesApplePayTests {
    /// Un mediodía fijo: fuera del silencio de noche, corra cuando corra la prueba.
    private let abierta: Date
    /// Cada prueba, su pago: lo aplazado y lo cancelado se apuntan por identificador en el proceso.
    private let referencia = NotificacionesQueSeLimpian.referenciaApplePay(UUID())
    private var id: String { NotificacionesQueSeLimpian.identificador(referencia: referencia) }
    private let minuto: TimeInterval = 60

    init() throws {
        abierta = try #require(Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 24, hour: 12)))
    }

    /// Lo que hace `abrirConRespaldo` cuando la tarjeta ya se abrió y volvió la llamada del token.
    private func programar(_ centro: CentroFalso) async {
        await LiveActivities24ApplePay.programarRespaldo(
            identificador: id, titulo: "PRUEBA Pago de S/ 10.00", cuerpo: "PRUEBA cuerpo",
            userInfo: [NotificacionesQueSeLimpian.clavePendiente: referencia], tipo: .captura,
            ahora: centro.ahora, centro: centro)
        AvisosGuardados24Almacen.descartar(id)
    }

    private func responde(_ centro: CentroFalso, abierta otra: Date? = nil) async {
        await LiveActivities24ApplePay.loAvisaElCorreo(
            referencia: referencia, abierta: otra ?? abierta, ahora: centro.ahora, centro: centro)
    }

    private func esperado(_ centro: CentroFalso, a minutos: Double, sourceLocation: SourceLocation = #_sourceLocation) {
        #expect(Array(centro.programadas.keys) == [id], sourceLocation: sourceLocation)
        let fecha = centro.programadas[id]?.fecha.timeIntervalSince(abierta) ?? -1
        #expect(abs(fecha - minutos * minuto) < 0.5, sourceLocation: sourceLocation)
    }

    // MARK: Cuándo queda programado

    @Test("sin la respuesta, a los 5 minutos de programarlo, como hoy")
    func sinBandera() async {
        let centro = CentroFalso(ahora: abierta)
        await programar(centro)
        esperado(centro, a: 5)
        #expect(centro.vecesProgramada == 1)
        #expect(centro.programadas[id]?.contenido.sound != nil)
    }

    @Test("la respuesta llega antes de programarlo: 10 minutos desde que se abrió la tarjeta, no desde la respuesta")
    func banderaAntes() async {
        let centro = CentroFalso(ahora: abierta.addingTimeInterval(4))
        await responde(centro)
        #expect(centro.programadas.isEmpty)
        await programar(centro)
        esperado(centro, a: 10)
        #expect(centro.vecesProgramada == 1)
        #expect(centro.programadas[id]?.contenido.sound != nil)
    }

    @Test("la respuesta llega mientras se programa: también gana")
    func banderaEnMedio() async {
        let centro = CentroFalso(ahora: abierta)
        centro.alPedirPermiso = { await responde(centro) }
        await programar(centro)
        esperado(centro, a: 10)
    }

    @Test("la respuesta llega después, al rotar el token: se corre con el mismo identificador, texto y sonido")
    func banderaDespues() async throws {
        let centro = CentroFalso(ahora: abierta)
        await programar(centro)
        let antes = try #require(centro.programadas[id]?.contenido)
        centro.ahora = abierta.addingTimeInterval(2 * minuto)
        await responde(centro)
        esperado(centro, a: 10)
        let despues = try #require(centro.programadas[id]?.contenido)
        #expect(despues.title == antes.title)
        #expect(despues.body == antes.body)
        #expect(despues.sound == antes.sound)
        #expect(despues.interruptionLevel == antes.interruptionLevel)
        #expect(despues.userInfo[NotificacionesQueSeLimpian.clavePendiente] as? String == referencia)
        #expect(despues.userInfo["deepLink"] as? String == "inbox")
    }

    @Test("repetirla en otra rotación no lo vuelve a correr")
    func banderaRepetida() async {
        let centro = CentroFalso(ahora: abierta)
        await programar(centro)
        await responde(centro)
        let veces = centro.vecesProgramada
        centro.ahora = abierta.addingTimeInterval(3 * minuto)
        await responde(centro)
        await responde(centro, abierta: centro.ahora)
        esperado(centro, a: 10)
        #expect(centro.vecesProgramada == veces)
    }

    // MARK: No revive

    @Test("si ya salió, la respuesta no lo vuelve a programar")
    func yaSono() async {
        let centro = CentroFalso(ahora: abierta)
        await programar(centro)
        #expect(centro.avanzar(a: abierta.addingTimeInterval(5 * minuto)).count == 1)
        await responde(centro)
        #expect(centro.programadas.isEmpty)
    }

    @Test("si el gasto ya se guardó o se descartó, tampoco: antes de programarlo, después o a la vez")
    func yaResuelto() async {
        // Después de programarlo.
        let despues = CentroFalso(ahora: abierta)
        await programar(despues)
        LiveActivities24Respaldo.cancelar(identificador: id, centro: despues)
        await responde(despues)
        #expect(despues.programadas.isEmpty)
        // Mientras se esperaba al servidor, antes de programarlo.
        await programar(despues)
        #expect(despues.programadas.isEmpty)
    }

    @Test("guardarlo mientras se aplaza no lo deja programado")
    func resueltoMientrasSeAplaza() async {
        let centro = CentroFalso(ahora: abierta)
        await programar(centro)
        centro.alProgramar = { LiveActivities24Respaldo.cancelar(identificador: id, centro: centro) }
        await responde(centro)
        #expect(centro.programadas.isEmpty)
    }

    @Test("guardarlo mientras se programa ya aplazado, tampoco")
    func resueltoMientrasSeProgramaAplazado() async {
        let centro = CentroFalso(ahora: abierta)
        await responde(centro)
        centro.alProgramar = { LiveActivities24Respaldo.cancelar(identificador: id, centro: centro) }
        await programar(centro)
        #expect(centro.programadas.isEmpty)
    }

    // MARK: Lo que oye la persona

    @Test("el aviso del correo, a los 5 o 6 minutos, lo encuentra programado: suena el del correo y el del teléfono no",
          arguments: [5.0, 6.0, 9.5])
    func suenaElDelCorreo(minutos: Double) async {
        let centro = CentroFalso(ahora: abierta)
        await responde(centro)
        await programar(centro)
        let salieron = centro.avanzar(a: abierta.addingTimeInterval(minutos * minuto))
        #expect(salieron.isEmpty)
        // Lo que hace la extensión al recibirlo (`ReemplazoEnLaExtension.preparar`; la paridad, en `NotificacionUnicaTests`).
        let pendiente = await centro.pendiente(id) != nil
        #expect(NotificacionUnicaApplePay.decidir(pendiente: pendiente, entregada: !salieron.isEmpty) == .suena)
        centro.quitarPendiente(id)
        #expect(centro.avanzar(a: abierta.addingTimeInterval(20 * minuto)).isEmpty)
    }

    @Test("si el del correo falla, suena el del teléfono a los 10 minutos; y uno del correo aún más tarde lo reemplaza callado")
    func elCorreoFalla() async throws {
        let centro = CentroFalso(ahora: abierta)
        await responde(centro)
        await programar(centro)
        let salieron = centro.avanzar(a: abierta.addingTimeInterval(10 * minuto + 1))
        #expect(salieron.count == 1)
        let aviso = try #require(salieron.first)
        #expect(aviso.contenido.sound != nil)
        #expect(aviso.contenido.interruptionLevel != .passive)
        let pendiente = await centro.pendiente(id) != nil
        #expect(NotificacionUnicaApplePay.decidir(pendiente: pendiente, entregada: true) == .callada)
    }

    // MARK: La respuesta del servidor

    @Test("solo `retirada_por_correo: true` lo aplaza, y `cierre_por_push` sigue diciendo lo mismo", arguments: [
        (#"{"registered":true,"expired":false,"cierre_por_push":false,"retirada_por_correo":true}"#, true, false),
        (#"{"registered":true,"expired":false,"cierre_por_push":true,"retirada_por_correo":true}"#, true, true),
        (#"{"registered":true,"expired":false,"cierre_por_push":true,"retirada_por_correo":false}"#, false, true),
        (#"{"registered":true,"expired":false,"cierre_por_push":true}"#, false, true),
        (#"no es json"#, false, false),
    ])
    func respuesta(cuerpo: String, avisa: Bool, cierra: Bool) async throws {
        let base = try #require(URL(string: "https://doble-aviso.local"))
        let client = BankEmailClient(baseURL: base, tokenProvider: { "jwt" }, urlSession: RespuestaFija(cuerpo))
        var veces = 0
        let resultado = await client.registerLiveActivityToken(["id": referencia], retiradaPorCorreo: { veces += 1 })
        #expect(resultado == cierra)
        #expect(veces == (avisa ? 1 : 0))
    }

    @Test("las dos llamadas del token (la primera y las rotaciones) escuchan la respuesta, y la hora sale de la tarjeta")
    func cableado() throws {
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let carpeta = raiz.appendingPathComponent("Yala/App/Logic/LiveActivities24")
        let token = try String(contentsOf: carpeta.appendingPathComponent("LiveActivities24PushToken.swift"), encoding: .utf8)
        let llamadas = token.components(separatedBy: ".registerLiveActivityToken(").count - 1
        #expect(llamadas == 2)
        #expect(token.components(separatedBy: "cuerpo, retiradaPorCorreo: avisaElCorreo(registro, venceEn: venceEn)").count - 1 == llamadas)
        #expect(token.contains("abierta: venceEn.addingTimeInterval(-LiveActivities24Gestor.vidaSinUsar)"))
        let applePay = try String(contentsOf: carpeta.appendingPathComponent("LiveActivities24ApplePay.swift"), encoding: .utf8)
        let abrir = try #require(applePay.range(of: "await abrir(pendiente: pendiente, monto: monto) else { return false }"))
        let programar = try #require(applePay.range(of: "await programarRespaldo(identificador: identificador"))
        #expect(abrir.upperBound < programar.lowerBound)
        #expect(applePay.components(separatedBy: "LiveActivities24Respaldo.programar(").count - 1 == 1)
    }
}
