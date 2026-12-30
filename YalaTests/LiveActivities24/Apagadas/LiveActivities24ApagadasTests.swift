//
//  LiveActivities24ApagadasTests.swift
//  YalaTests
//
//  Con las Live Activities apagadas en Ajustes de iOS, todo gasto avisa en el acto (YAL-819). El del correo del banco lo
//  abre el servidor, así que la app se lo tiene que decir. Lo que fija, por gravedad:
//   - cada cambio llega al servidor, también uno que ocurre mientras sale otro, y si no sale se reintenta;
//   - si no cambió nada, no se repite;
//   - apagadas, vale sin token de inicio; sin cuenta conectada al correo no se manda nada;
//   - Apple Pay y el pago planificado no abren tarjeta: quien llama manda la notificación de siempre.
//  Lo del servidor: `gateway/test/liveactivityApagadas/`.
//

import Foundation
import Testing
@testable import Yala

@Suite("Live Activities apagadas · aviso al momento", .serialized)
@MainActor
struct LiveActivities24ApagadasTests {

    /// El iPhone y el servidor de mentira.
    private final class Escena {
        var habilitadas = true
        var token: String? = "aa11"
        var tokenAviso: String? = "ef22"
        var responde: Bool? = true
        var puedeEnviar = true
        var enviados: [[String: Any]] = []
        var alEnviar: (() async -> Void)?
        let suite = "LiveActivities24Apagadas-\(UUID().uuidString)"
        let defaults: UserDefaults

        init() throws { defaults = try #require(testDefaults(suiteName: suite)) }
        func limpiar() { defaults.removePersistentDomain(forName: suite) }

        /// `true`/`false` por cada envío, en orden.
        var activas: [Bool?] { enviados.map { $0["activas"] as? Bool } }

        func registrar(ahora: Date = .now) async {
            await LiveActivities24Correo.registrarInicio(
                ahora: ahora, defaults: defaults, puedeEnviar: puedeEnviar, habilitadas: { self.habilitadas },
                tokenDeTarjeta: { self.token }, tokenDeAviso: { self.tokenAviso },
                enviar: { cuerpo in
                    self.enviados.append(cuerpo)
                    let alEnviar = self.alEnviar
                    self.alEnviar = nil
                    await alEnviar?()
                    return self.responde
                })
        }
    }

    // MARK: Lo que se le dice al servidor

    @Test func cadaCambio_seMandaUnaVez() async throws {
        let e = try Escena()
        defer { e.limpiar() }
        let (cambios, llega) = AsyncStream.makeStream(of: Bool.self)
        // iOS repite el mismo estado: solo cuentan los cambios.
        for valor in [true, true, false, false, true] { llega.yield(valor) }
        llega.finish()
        var estados = [true, true, false, false, true]
        await LiveActivities24Correo.observarPermiso(cambios) {
            e.habilitadas = estados.removeFirst()
            await e.registrar()
        }
        #expect(estados.isEmpty)
        #expect(e.activas == [true, false, true])
    }

    @Test func apagadas_mandaElEstadoConElTelefono_aunqueIOSNoDeTokenDeInicio() async throws {
        let e = try Escena()
        defer { e.limpiar() }
        e.habilitadas = false
        e.token = nil
        await e.registrar()
        let cuerpo = try #require(e.enviados.first)
        #expect(cuerpo["activas"] as? Bool == false)
        #expect(cuerpo["tokenAviso"] as? String == "ef22")
        #expect(cuerpo["token"] == nil)
        // El silencio y los textos siguen haciendo falta: de noche, el aviso va sin sonar.
        #expect(cuerpo["silencio"] != nil)
        #expect(cuerpo["plantilla"] != nil)
    }

    @Test func siNoSale_seReintentaEnLaSiguienteOcasion() async throws {
        let e = try Escena()
        defer { e.limpiar() }
        e.habilitadas = false
        e.responde = nil
        await e.registrar()
        e.responde = true
        await e.registrar()
        await e.registrar()
        #expect(e.activas == [false, false])
    }

    /// Se encienden mientras sale el aviso de que se apagaron: el servidor se tiene que quedar con lo último.
    @Test func unCambioMientrasSaleOtro_noSePierde() async throws {
        let e = try Escena()
        defer { e.limpiar() }
        e.habilitadas = false
        e.alEnviar = {
            e.habilitadas = true
            await e.registrar()
        }
        await e.registrar()
        #expect(e.activas == [false, true])
    }

    @Test func sinCuentaConectadaAlCorreo_oSinNadaQueIdentifiqueElTelefono_noMandaNada() async throws {
        let e = try Escena()
        defer { e.limpiar() }
        e.habilitadas = false
        e.puedeEnviar = false
        await e.registrar()
        e.puedeEnviar = true
        e.token = nil
        e.tokenAviso = nil
        await e.registrar()
        // Encendidas y sin token de inicio todavía: no hay con qué abrir la tarjeta.
        e.habilitadas = true
        e.tokenAviso = "ef22"
        await e.registrar()
        #expect(e.enviados.isEmpty)
    }

    // MARK: Apple Pay y el pago planificado

    @Test func applePay_apagadas_noAbreTarjeta_yQuienLlamaAvisa() async {
        LiveActivities24Gestor.habilitadasEnPruebas = false
        defer { LiveActivities24Gestor.habilitadasEnPruebas = nil }
        let pago = ApplePayPendingExpense(rawAmount: "S/ 12.50", merchant: "PRUEBA-Tambo",
                                          savedAt: Date.now.timeIntervalSince1970)
        let abierta = await LiveActivities24ApplePay.abrirConRespaldo(
            pendiente: pago, monto: "S/ 12.50", titulo: "PRUEBA", cuerpo: "PRUEBA",
            referencia: NotificacionesQueSeLimpian.referenciaApplePay(pago.id))
        #expect(!abierta)
        #expect(await LiveActivities24ApplePay.completarTarjetaDelCorreo(pendiente: pago) == false)
    }

    @Test func pagoPlanificado_apagadas_noAbreTarjeta_yQuienLlamaAvisa() async throws {
        LiveActivities24Gestor.habilitadasEnPruebas = false
        defer { LiveActivities24Gestor.habilitadasEnPruebas = nil }
        let categoria = Category(name: "PRUEBA-Ocio", colorHex: "#000000", isIncome: false)
        let pago = ScheduledPayment(name: "PRUEBA-Netflix", amount: 44.9, currencyCode: "PEN",
                                    subcategory: Subcategory(name: "PRUEBA-Streaming", category: categoria),
                                    nextDueDate: .now)
        #expect(LiveActivities24Logica.pagoAbreTarjeta(
            esDeGrupo: pago.isGroupPayment, esIngreso: pago.transactionType == "income",
            tieneCategoria: pago.subcategory != nil, montoVariable: pago.isVariableAmount))
        #expect(await LiveActivities24Pago.abrir(
            payment: pago, vencimiento: .now, titulo: "PRUEBA", cuerpo: "PRUEBA", enlace: "PRUEBA") == false)
    }

    /// Los dos que llaman: si la tarjeta no se abre, la notificación de siempre va justo después, sin otra condición.
    @Test func quienLlama_mandaLaDeSiempreSiNoSeAbre() throws {
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        func fuente(_ ruta: String) throws -> String {
            try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8)
                .split(whereSeparator: \.isWhitespace).joined(separator: " ")
        }
        #expect(try fuente("Yala/App/Intents/QuickExpenseIntent.swift").contains(
            "await registroServidor?.value return .result() } await NotificationService.shared.sendNotification( title: joined?.titulo ?? notifTitle,"))
        #expect(try fuente("Yala/Services/ScheduledPaymentNotificationService.swift").contains(
            "if !openedCard { guard await sendPaymentNotification(payment: payment, type: .dueToday) else { continue } }"))
    }
}
