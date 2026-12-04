//
//  MetricsClient.swift
//  Yala
//
//  Cliente HTTP del POST /metrics del gateway (molde RemoteConfigClient: público,
//  sin auth/attest, SyncHTTPSession inyectable, jamás bloquea nada).
//

import Foundation
import os

/// Resultado de un envío, decide qué hace el spool con el batch.
nonisolated enum MetricsSendOutcome {
    /// 2xx — entregado, retirar del spool.
    case delivered
    /// 4xx — el server RECHAZÓ el batch (bug de construcción nuestro o binding ausente
    /// jamás — eso responde 200). Retirar igualmente: reintentar un body inválido
    /// atascaría la cabeza del spool para siempre. El breadcrumb lo delata.
    case dropped
    /// Red caída / 5xx — conservar en el spool; el próximo trigger reintenta.
    case retry
}

@MainActor
final class MetricsClient {

    private let baseURL: URL
    private let urlSession: SyncHTTPSession

    init(baseURL: URL = ProxyConfig.baseURL, urlSession: SyncHTTPSession = URLSession.shared) {
        self.baseURL = baseURL
        self.urlSession = urlSession
    }

    func send(install: String, app: String?, events: [MetricsEvent]) async -> MetricsSendOutcome {
        // Lote 4 de 2.3: cada evento en la forma que el gateway acepta, ANTES de enviar. Un evento malo ya no se lleva por
        // delante al lote (`MetricsEventSanitizer`).
        let sanitized = MetricsEventSanitizer.sanitize(events)
        for fix in sanitized.fixes {
            MetricsBreadcrumb.sanitized(fix: fix.fix.rawValue, kind: events[fix.index].e, name: fix.name)
        }
        let events = sanitized.events
        guard !events.isEmpty else { return .delivered }
        var request = URLRequest(url: baseURL.appendingPathComponent("metrics"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        do {
            request.httpBody = try JSONEncoder().encode(
                MetricsRequestBody(v: 1, install: install, app: MetricsEventSanitizer.sanitizedApp(app), events: events))
        } catch {
            // Encode imposible con structs planos; si ocurre, el batch jamás será enviable.
            MetricsBreadcrumb.sendDropped(reason: "encode")
            return .dropped
        }
        do {
            let (_, response) = try await urlSession.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? -1
            switch status {
            case 200...299:
                return .delivered
            case 400...499:
                MetricsBreadcrumb.sendDropped(reason: "status_\(status)")
                return .dropped
            default:
                MetricsBreadcrumb.sendRetry(reason: "status_\(status)")
                return .retry
            }
        } catch {
            // Offline/timeout = normal; el spool conserva y el próximo trigger reintenta.
            MetricsBreadcrumb.sendRetry(reason: String(describing: type(of: error)))
            return .retry
        }
    }
}

// MARK: - Breadcrumb (Console.app, fuera de #if DEBUG, sin PII)

/// Rastros del pipeline de telemetría propia (molde RemoteConfigBreadcrumb). Sin PII:
/// solo motivos/counts — jamás bodies ni el install hash.
nonisolated enum MetricsBreadcrumb {
    private static let logger = Logger(subsystem: "com.yala", category: "Metrics")

    static func sendDropped(reason: String) {
        logger.notice("Metrics sendDropped reason=\(reason, privacy: .public)")
    }

    static func sendRetry(reason: String) {
        logger.notice("Metrics sendRetry reason=\(reason, privacy: .public)")
    }

    /// Lote 4 de 2.3: un evento que se arregló (o no viajó) para que el gateway no rechace el lote. `name` es el slug del
    /// evento, ya sin PII por contrato; si no cumple el patrón, se recorta a 64 y solo con caracteres seguros.
    static func sanitized(fix: String, kind: String, name: String) {
        let safeName = String(name.prefix(64).map { $0.isASCII && ($0.isLetter || $0.isNumber || "_.-".contains($0)) ? $0 : "?" })
        logger.notice("Metrics sanitized fix=\(fix, privacy: .public) e=\(kind, privacy: .public) n=\(safeName, privacy: .public)")
    }

    static func drained(count: Int) {
        logger.notice("Metrics drained count=\(count, privacy: .public)")
    }
}
