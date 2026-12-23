//
//  ConciliadorIAServicio.swift
//  Yala
//
//  La llamada de `ConciliadorIA` al gateway (`statement.match`). Si no hay permiso, no hay red, la IA falla o tarda más de
//  `ConciliadorIA.espera`, devuelve `nil` y la conciliación sigue con lo que vio la app.
//

import Foundation
import OpenAI

@MainActor
enum ConciliadorIAServicio {

    enum Fallo: Error { case sinRespuesta }

    /// Si se puede preguntar a la IA por los registros de la persona.
    enum Permiso: Equatable {
        case concedido
        /// Falta aceptar el permiso propio del conciliador: se pregunta.
        case falta
        /// Sin el permiso general de IA: no se pregunta aquí.
        case no
    }

    /// Con los datos en la cuenta de Yala basta el permiso de IA vigente, que ya lo dice («la IA puede leer además todos tus
    /// datos que hagan falta»). En iCloud privado ese permiso no dice que viajen registros, así que el conciliador pide el
    /// suyo la primera vez que hace falta (decisión de Jürgen, 23-dic-2026: IA para todos). Va aparte y no como una versión
    /// nueva del de voz y foto, que apagaría la Bandeja con IA a quien no lo volviera a aceptar.
    static func permiso(general: Bool, enLaNube: Bool, propio: Bool) -> Permiso {
        guard general else { return .no }
        return enLaNube || propio ? .concedido : .falta
    }

    static let clavePermiso = "conciliador.aiRecordsConsent"
    /// Sustituible en los tests.
    static var almacen: UserDefaults = .standard

    /// Sustituible en los tests.
    static var permisoActual: @MainActor () -> Permiso = {
        permiso(general: AIConsentRevision.hasCurrentProcessingConsent(), enLaNube: CloudSyncFlags.storageMode == .cloud,
                propio: almacen.bool(forKey: clavePermiso))
    }

    static func aceptarPermiso() { almacen.set(true, forKey: clavePermiso) }

    /// Quien retira el permiso general de IA retira también este: al volver a darlo, el conciliador pregunta otra vez.
    static func retirarPermiso() { almacen.removeObject(forKey: clavePermiso) }

    /// Lo que contesta la IA. Sustituible en los tests y en XCUITest.
    static var transporte: @MainActor (ConciliadorIA.Peticion) async throws -> ConciliadorIA.Respuesta = { peticion in
        #if DEBUG
        if let perfil = ConciliadorSemillaUITest.perfil { return ConciliadorSemillaUITest.respuestaIA(perfil, peticion) }
        #endif
        return try await pedir(peticion)
    }

    /// Los pares para esta petición, o `nil` si no llegaron a tiempo o no se puede pedir.
    static func pares(_ peticion: ConciliadorIA.Peticion, espera: Duration = ConciliadorIA.espera) async
        -> ConciliadorIA.Respuesta? {
        guard permisoActual() == .concedido else { return nil }
        // La carrera va con un stream y no con un grupo de tareas: el grupo espera a todos sus hijos, y el token de App
        // Attest no atiende a la cancelación (hasta 90 s).
        let (primera, llega) = AsyncStream<ConciliadorIA.Respuesta?>.makeStream()
        let llamada = Task { @MainActor in
            do {
                llega.yield(try await transporte(peticion))
            } catch {
                #if DEBUG
                print("ConciliadorIAServicio: Error: \(error)")
                #endif
                llega.yield(nil)
            }
        }
        let tope = Task {
            do { try await Task.sleep(for: espera) } catch { return }
            llega.yield(nil)
        }
        defer {
            llamada.cancel()
            tope.cancel()
            llega.finish()
        }
        for await respuesta in primera { return respuesta }
        return nil
    }

    /// Modelo y formato los decide la fila del gateway (`managed`, JSON estricto).
    static func pedir(_ peticion: ConciliadorIA.Peticion) async throws -> ConciliadorIA.Respuesta {
        let client = try await ProxyClientFactory.makeOpenAI(task: .statementMatch)
        let query = ChatQuery(
            messages: [
                .system(.init(content: .textContent(peticion.sistema))),
                .user(.init(content: .string(peticion.usuario))),
            ],
            model: .gpt4_1_mini,
            responseFormat: .jsonObject,
            temperature: 0
        )
        let result = try await client.chats(query: query)
        guard let content = result.choices.first?.message.content else { throw Fallo.sinRespuesta }
        return try JSONDecoder().decode(ConciliadorIA.Respuesta.self, from: Data(content.utf8))
    }
}
