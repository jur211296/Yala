//
//  FirmaDeOfertaClient.swift
//  Yala
//
//  `POST /v1/pro/offer-signature` (YAL-42): el gateway firma la oferta promocional de una campaña vigente. Se pide al tocar
//  comprar y se usa una sola vez. La sesión es la de App Attest en `Authorization`, como la IA y los tipos de cambio; no
//  pide cuenta de Yala (`requireSession`, `gateway/src/ofertasPro/ruta.ts`).
//

import Foundation

nonisolated struct FirmaDeOferta: Decodable, Equatable, Sendable {
    let campaignId: String
    let productId: String
    let offerId: String
    let jws: String
}

enum FirmaDeOfertaError: Error, Equatable {
    /// La campaña terminó, no empezó, no existe, cambió, o el servidor no puede firmar: la oferta se quita.
    case retirada
    /// Límite de peticiones, red o un fallo pasajero: la oferta sigue y se puede reintentar.
    case pasajero
}

@MainActor
struct FirmaDeOfertaClient {
    var baseURL: URL = ProxyConfig.baseURL
    var urlSession: SyncHTTPSession = URLSession.shared
    /// Los tests lo sustituyen: el de verdad llama a App Attest.
    var token: @MainActor () async throws -> String = { try await AppAttestClient.shared.currentSessionToken() }
    var olvidarToken: @MainActor (String) -> Void = { AppAttestClient.shared.discardSessionToken(ifEqualTo: $0) }

    private struct SobreDeError: Decodable {
        struct Dentro: Decodable { let code: String? }
        let error: Dentro?
    }

    func firmar(campaignID: String, transactionID: UInt64) async throws -> FirmaDeOferta {
        let (datos, estado) = try await pedir(campaignID: campaignID, transactionID: transactionID)
        // Un 401 dice que el token de App Attest ya no vale: se olvida y se reintenta una vez con otro.
        guard estado == 401 else { return try leer(datos, estado) }
        let (segundos, segundo) = try await pedir(campaignID: campaignID, transactionID: transactionID)
        return try leer(segundos, segundo)
    }

    private func pedir(campaignID: String, transactionID: UInt64) async throws -> (Data, Int) {
        do {
            let sesion = try await token()
            var peticion = URLRequest(url: baseURL.appendingPathComponent("v1/pro/offer-signature"))
            peticion.httpMethod = "POST"
            peticion.timeoutInterval = 20
            peticion.setValue("application/json", forHTTPHeaderField: "Content-Type")
            peticion.setValue("Bearer \(sesion)", forHTTPHeaderField: "Authorization")
            peticion.httpBody = try JSONEncoder().encode(
                ["campaignId": campaignID, "transactionId": String(transactionID)])
            let (datos, respuesta) = try await urlSession.data(for: peticion)
            guard let http = respuesta as? HTTPURLResponse else { throw FirmaDeOfertaError.pasajero }
            if http.statusCode == 401 { olvidarToken(sesion) }
            return (datos, http.statusCode)
        } catch {
            #if DEBUG
            print("FirmaDeOfertaClient: Error: \(error)")
            #endif
            throw FirmaDeOfertaError.pasajero
        }
    }

    private func leer(_ datos: Data, _ estado: Int) throws -> FirmaDeOferta {
        switch estado {
        case 200:
            do {
                return try JSONDecoder().decode(FirmaDeOferta.self, from: datos)
            } catch {
                #if DEBUG
                print("FirmaDeOfertaClient: Error: \(error)")
                #endif
                throw FirmaDeOfertaError.pasajero
            }
        case 403:
            throw FirmaDeOfertaError.retirada
        case 503 where codigo(datos) == "pro_offers_not_configured":
            throw FirmaDeOfertaError.retirada
        default:
            throw FirmaDeOfertaError.pasajero
        }
    }

    private func codigo(_ datos: Data) -> String? {
        do {
            return try JSONDecoder().decode(SobreDeError.self, from: datos).error?.code
        } catch {
            return nil
        }
    }
}
