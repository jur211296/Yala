//
//  TelemetriaLoteConEventoMaloTests.swift
//  YalaTests / Finde23GruposYMonitoreo
//
//  Lote 4 de 2.3 · card «Telemetría: algunos eventos se apuntan como enviados y no llegan a Analytics Engine».
//
//  La causa medida de la card fue el muestreo de Analytics Engine (arreglada en el gateway, `finde23-metrics.test.ts`). Aquí
//  se cierra el otro camino de pérdida: un solo evento inválido hacía que el gateway rechazara el lote entero (400) y el
//  cliente lo retirara de la cola (`.dropped`) con los eventos buenos dentro. Se fija que el cliente manda cada evento en la
//  forma que el gateway acepta
//  (`MetricsEventSanitizer`, mismas reglas que `eventRejection` de `gateway/src/metrics.ts`):
//   1. el lote con un canario de detalle vacío viaja entero, sin ese detalle;
//   2. cada regla, una a una, contra el body que de verdad sale por la red (stub HTTP);
//   3. un lote que se queda sin eventos no sale a la red y se da por entregado (no atasca la cola);
//   4. un `x` no finito ya no tumba el lote en el `JSONEncoder`;
//   5. paridad con el gateway: las constantes del saneado son las del `metrics.ts`.
//

import Foundation
import Testing

@testable import Yala

@Suite("Lote 4 · un evento malo ya no se lleva el lote de telemetría", .serialized)
@MainActor
struct TelemetriaLoteConEventoMaloTests {

    final class CapturingSession: SyncHTTPSession, @unchecked Sendable {
        var bodies: [Data] = []
        func data(for request: URLRequest) async throws -> (Data, URLResponse) {
            bodies.append(request.httpBody ?? Data())
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (Data(#"{"ok":true}"#.utf8), response)
        }
    }

    private func sent(_ session: CapturingSession) throws -> MetricsRequestBody {
        let body = try #require(session.bodies.last)
        return try JSONDecoder().decode(MetricsRequestBody.self, from: body)
    }

    private func send(_ events: [MetricsEvent], app: String? = "2.3") async -> (MetricsSendOutcome, CapturingSession) {
        let session = CapturingSession()
        let client = MetricsClient(baseURL: URL(string: "https://gw.test")!, urlSession: session)
        let outcome = await client.send(install: "ed1644d60b472795", app: app, events: events)
        return (outcome, session)
    }

    // MARK: - (1) El lote medido

    @Test func batchWithAnEmptyDetailCanary_travelsWhole_withoutThatDetail() async throws {
        let (outcome, session) = await send([
            .use(.panel),
            .canary(name: "algunCanario", detail: "", value: 1),
            .use(.primerosPasosVe),
        ])
        guard case .delivered = outcome else { Issue.record("\(outcome)"); return }
        let body = try sent(session)
        #expect(body.events.map(\.n) == ["panel", "algunCanario", "primeros.pasos.ve"])
        #expect(body.events[1].d == nil, "el detalle vacío viajó y el gateway habría rechazado el lote")
    }

    // MARK: - (2) Cada regla, contra lo que sale por la red

    @Test func eachRule_onTheWireBody() async throws {
        let long = String(repeating: "á", count: 200)
        let (_, session) = await send([
            MetricsEvent(e: "purchase"),                                  // tipo desconocido → fuera
            MetricsEvent(e: "use"),                                       // use sin nombre → fuera
            MetricsEvent(e: "canary", n: "con espacio"),                  // nombre fuera del patrón → fuera
            MetricsEvent(e: "canary", n: String(repeating: "a", count: 65)),  // nombre largo → fuera
            MetricsEvent(e: "canary", n: "largo", d: long),               // detalle largo → recortado
            MetricsEvent(e: "ping"),                                      // bueno
        ], app: String(repeating: "9", count: 40))                        // versión de más de 32 → sin versión
        let body = try sent(session)
        #expect(body.events.map(\.e) == ["canary", "ping"])
        let trimmed = try #require(body.events.first?.d)
        #expect(trimmed.utf16.count <= 128 && trimmed.utf16.count >= 127)
        #expect(long.hasPrefix(trimmed), "el recorte partió un carácter")
        #expect(body.app == nil)
    }

    @Test func aValidEvent_isNotTouched() {
        let events: [MetricsEvent] = [
            .ping(), .register(kind: "local", detail: "initial"), .use(.altaPasoProposito),
            .canary(name: "appEntityShortcutIDsRegenerated", detail: "acc=0|sub=0", value: 3),
        ]
        let outcome = MetricsEventSanitizer.sanitize(events)
        #expect(outcome.events == events)
        #expect(outcome.fixes.isEmpty)
    }

    // MARK: - (3) Sin nada que enviar no sale a la red

    @Test func batchLeftEmpty_isNotSent_andCountsAsDelivered() async {
        let (outcome, session) = await send([MetricsEvent(e: "purchase"), MetricsEvent(e: "use")])
        guard case .delivered = outcome else { Issue.record("\(outcome)"); return }
        #expect(session.bodies.isEmpty)
    }

    // MARK: - (4) Un valor no finito ya no tumba el lote en el encoder

    @Test func nonFiniteValue_dropsOnlyThatEvent() async throws {
        let (outcome, session) = await send([
            MetricsEvent(e: "canary", n: "malo", x: .nan),
            MetricsEvent(e: "canary", n: "infinito", x: .infinity),
            .use(.panel),
        ])
        guard case .delivered = outcome else { Issue.record("el lote se perdió: \(outcome)"); return }
        #expect(try sent(session).events.map(\.n) == ["panel"])
    }

    // MARK: - (5) Paridad con el gateway

    /// Si el gateway cambia sus límites, el saneado del cliente tiene que cambiar con él.
    @Test func constants_matchTheGateway() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let gateway = try String(contentsOf: root.appendingPathComponent("gateway/src/metrics.ts"), encoding: .utf8)
        #expect(gateway.contains(#"const EVENT_KINDS = new Set(["ping", "register", "canary", "use"]);"#))
        #expect(MetricsEventSanitizer.kinds == ["ping", "register", "canary", "use"])
        #expect(gateway.contains("const NAME_RE = /^[A-Za-z0-9_.-]{1,\(MetricsEventSanitizer.maxNameLength)}$/;"))
        #expect(gateway.contains("const MAX_DETAIL_CHARS = \(MetricsEventSanitizer.maxDetailLength);"))
        #expect(gateway.contains("const MAX_APP_CHARS = \(MetricsEventSanitizer.maxAppLength);"))
        #expect(gateway.contains(#"if (typeof e.d === "string" && e.d.length === 0) return "empty_detail";"#))
    }
}
