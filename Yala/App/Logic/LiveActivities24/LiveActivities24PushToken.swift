//
//  LiveActivities24PushToken.swift
//  Yala
//
//  Live Activity de Apple Pay que cierra el servidor (2.4, pieza 2b, YAL-408). Cuando la app puede hablar con el gateway
//  (reenvío del banco, nube y sesión: `ApplePayPendienteServidor.debeRegistrarAhora`), la tarjeta se abre con token de
//  push y se queda VIVA: el correo del banco que confirma el pago la pasa a «El banco lo confirmó», y si no llega en sus
//  5 minutos el cron del gateway la retira. Para eso el gateway guarda, junto al registro de la pieza 2a (mismo `id`), el
//  token, los dos estados ya traducidos y la hora de vencimiento.
//
//  Solo se queda viva si el gateway contesta `cierre_por_push: true` (bandera `LIVEACTIVITY_PUSH` y la llave de APNs).
//  Sin token a tiempo, sin respuesta, o con cualquier otra cosa, la tarjeta se termina en el acto con su retiro a los
//  5 minutos, igual que hoy (`LiveActivities24Gestor.abrirConRetiro`). Y si iOS no la quitara, `barrer()` la retira al
//  volver a Yala.
//

import ActivityKit
import Foundation

@MainActor
enum LiveActivities24PushToken {
    /// Lo que se espera a que iOS entregue el primer token. Suele llegar en milisegundos; el intent tiene poco presupuesto.
    nonisolated static let esperaToken: Duration = .seconds(2)

    /// El token que da un build de desarrollo va al APNs de sandbox. Sigue a DEBUG/Release como el token de la app
    /// (`PushTokenRegistrar.currentPlatform`).
    nonisolated static var esSandbox: Bool {
        #if DEBUG
        return true
        #else
        return false
        #endif
    }

    // MARK: Lo puro

    nonisolated static func hex(_ token: Data) -> String {
        token.map { String(format: "%02x", $0) }.joined()
    }

    /// El estado como objeto JSON, con el `JSONEncoder` por defecto: es como ActivityKit decodifica el `content-state` de
    /// un push (las fechas en segundos desde 2001). `nil` si no se puede codificar.
    nonisolated static func estadoJSON(_ estado: TarjetaVivaEstado) -> [String: Any]? {
        do {
            let data = try JSONEncoder().encode(estado)
            return try JSONSerialization.jsonObject(with: data) as? [String: Any]
        } catch {
            #if DEBUG
            print("LiveActivities24PushToken: Error: \(error)")
            #endif
            return nil
        }
    }

    /// El cuerpo de `POST /mail/applepay-pendiente` con lo de la pieza 2b: el de la 2a más el token, los dos estados y
    /// `vence_en` en milisegundos. `nil` si algún estado no se puede codificar (entonces no se registra nada).
    nonisolated static func cuerpo(
        registro: ApplePayPendienteRegistro, token: Data, sandbox: Bool,
        confirmado: TarjetaVivaEstado, vencido: TarjetaVivaEstado, venceEn: Date
    ) -> [String: Any]? {
        guard !token.isEmpty, let estadoConfirmado = estadoJSON(confirmado), let estadoVencido = estadoJSON(vencido)
        else { return nil }
        var cuerpo = registro.cuerpo
        cuerpo["activity_push_token"] = hex(token)
        cuerpo["activity_push_sandbox"] = sandbox
        cuerpo["estado_confirmado"] = estadoConfirmado
        cuerpo["estado_vencido"] = estadoVencido
        cuerpo["vence_en"] = (venceEn.timeIntervalSince1970 * 1000).rounded()
        return cuerpo
    }

    /// El registro del pago, como lo arma el intent para la pieza 2a. `nil` sin importe legible.
    nonisolated static func registro(_ pendiente: ApplePayPendingExpense, referencia: String) -> ApplePayPendienteRegistro? {
        guard let parsed = ApplePayAmountParser.parse(pendiente.rawAmount), parsed.amount != 0 else { return nil }
        return ApplePayPendienteRegistro.make(
            referencia: referencia, parsed: parsed,
            merchant: pendiente.merchant?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "",
            card: pendiente.card?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "",
            savedAt: pendiente.savedAt)
    }

    // MARK: El cierre por el servidor

    /// Lo que `abrirConRetiro` pregunta con la tarjeta recién abierta: ¿la cierra el servidor? `nil` cuando no hay a quién
    /// preguntar, y entonces la tarjeta se abre sin token, como hoy.
    static func cierrePorServidor(
        pendiente: ApplePayPendingExpense, referencia: String,
        confirmado: TarjetaVivaEstado, vencido: TarjetaVivaEstado,
        puedeRegistrar: Bool? = nil,
        client: @escaping @MainActor () -> BankEmailClient = { BankEmailDraftService.makeClient() }
    ) -> ((Activity<TarjetaApplePayAtributos>) async -> Bool)? {
        guard puedeRegistrar ?? ApplePayPendienteServidor.debeRegistrarAhora(), let registro = registro(pendiente, referencia: referencia) else { return nil }
        return { actividad in
            guard let token = await primerToken(de: actividad) else { return false }
            let venceEn = actividad.content.staleDate ?? Date.now.addingTimeInterval(LiveActivities24Gestor.vidaSinUsar)
            guard let cuerpo = cuerpo(registro: registro, token: token, sandbox: esSandbox,
                                      confirmado: confirmado, vencido: vencido, venceEn: venceEn) else { return false }
            let cliente = client()
            let cierra = await cliente.registerLiveActivityToken(
                cuerpo, retiradaPorCorreo: avisaElCorreo(registro, venceEn: venceEn))
            if cierra { seguirRotacion(actividad, ultimo: token, registro: registro, confirmado: confirmado,
                                       vencido: vencido, venceEn: venceEn, client: cliente) }
            return cierra
        }
    }

    /// El primer token de la tarjeta, o `nil` si iOS no lo da dentro de `esperaToken`.
    static func primerToken(de actividad: Activity<TarjetaApplePayAtributos>, limite: Duration = esperaToken) async -> Data? {
        if let token = actividad.pushToken { return token }
        let espera = Task { @MainActor () -> Data? in
            for await token in actividad.pushTokenUpdates { return token }
            return nil
        }
        return await ApplePayPendienteServidor.primero(espera, limit: limite, alVencer: nil)
    }

    /// iOS puede rotar el token mientras la tarjeta vive: el nuevo se manda con el mismo `id` y el gateway reemplaza el
    /// anterior. Solo mientras dure el proceso que la abrió; si muere antes, el cron la retira con el último token, y si
    /// ese ya no vale, `barrer()` al volver a Yala.
    private static func seguirRotacion(
        _ actividad: Activity<TarjetaApplePayAtributos>, ultimo: Data, registro: ApplePayPendienteRegistro,
        confirmado: TarjetaVivaEstado, vencido: TarjetaVivaEstado, venceEn: Date, client: BankEmailClient
    ) {
        Task { @MainActor in
            var anterior = ultimo
            for await token in actividad.pushTokenUpdates where token != anterior {
                anterior = token
                guard let cuerpo = cuerpo(registro: registro, token: token, sandbox: esSandbox,
                                          confirmado: confirmado, vencido: vencido, venceEn: venceEn) else { continue }
                _ = await client.registerLiveActivityToken(
                    cuerpo, retiradaPorCorreo: avisaElCorreo(registro, venceEn: venceEn))
            }
        }
    }

    /// Lo que se hace si el servidor dice que la tarjeta del correo ya cubre este gasto (YAL-661). La espera se cuenta desde
    /// que se abrió la tarjeta, que venció a los `vidaSinUsar` de abrirse, no desde la respuesta.
    private static func avisaElCorreo(_ registro: ApplePayPendienteRegistro, venceEn: Date) -> @MainActor () async -> Void {
        {
            await LiveActivities24ApplePay.loAvisaElCorreo(
                referencia: registro.id, abierta: venceEn.addingTimeInterval(-LiveActivities24Gestor.vidaSinUsar))
        }
    }
}

// MARK: - Los dos estados que pinta el servidor

extension LiveActivities24ApplePay {
    /// «El banco lo confirmó»: la propuesta con su título cambiado y los mismos botones, que siguen sirviendo.
    static func estadoConfirmado(_ datos: ApplePayTarjetaDatos) -> TarjetaVivaEstado {
        var estado = Self.estado(datos, fase: .propuesta)
        let viejo = estado.titulo
        estado.titulo = LiveActivities24Texto.ApplePay.confirmadoTitulo
        if estado.resumenAccesible.hasPrefix(viejo) {
            estado.resumenAccesible = estado.titulo + estado.resumenAccesible.dropFirst(viejo.count)
        }
        return estado
    }

    /// Al vencer sin confirmación: la propuesta sin botones (el servidor la retira enseguida).
    static func estadoVencido(_ datos: ApplePayTarjetaDatos) -> TarjetaVivaEstado {
        var estado = Self.estado(datos, fase: .propuesta)
        estado.botones = []
        return estado
    }
}

extension LiveActivities24Texto.ApplePay {
    /// Pieza 2b: el correo del banco confirmó el pago y el servidor cambió la tarjeta (`LiveActivities24.strings`).
    static var confirmadoTitulo: String { LiveActivities24Texto.string("applePay.confirmado.titulo") }
}
