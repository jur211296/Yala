//
//  Paridad2PlanGratisTests.swift
//  YalaTests
//
//  El plan gratis, la misma regla en la app y en la web y contada en la cuenta (YAL-860): 5 notas y 5 fotos de prueba
//  (AJU-07) y una conciliación al mes (AJU-08). La mitad del servidor: `gateway/test/paridad2-plan-gratis/`.
//

import Foundation
import Testing

@testable import Yala

/// Contesta por turno y guarda lo que se le mandó.
nonisolated private final class CuentaDeMentira: SyncHTTPSession, @unchecked Sendable {
    var respuestas: [(Int, String)]
    private(set) var peticiones: [URLRequest] = []

    init(_ respuestas: [(Int, String)] = []) { self.respuestas = respuestas }

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        peticiones.append(request)
        guard !respuestas.isEmpty else { throw URLError(.notConnectedToInternet) }
        let (estado, cuerpo) = respuestas.removeFirst()
        let url = try #require(request.url)
        let http = try #require(HTTPURLResponse(url: url, statusCode: estado, httpVersion: nil, headerFields: nil))
        return (Data(cuerpo.utf8), http)
    }

    /// Lo que se pidió gastar en la petición `n`.
    func gastar(_ n: Int) throws -> [String: String]? {
        let cuerpo = try #require(peticiones[n].httpBody)
        let json = try #require(try JSONSerialization.jsonObject(with: cuerpo) as? [String: Any])
        return json["gastar"] as? [String: String]
    }
}

@Suite("Paridad 2 · el plan gratis se cuenta en la cuenta")
@MainActor
struct Paridad2PlanGratisTests {

    private let ana = "11111111-2222-3333-4444-555555555555"
    private let lima = TimeZone(identifier: "America/Lima") ?? .gmt

    private func dia(_ anio: Int, _ mes: Int, _ dia: Int, hora: Int = 12, zona: TimeZone = .current) throws -> Date {
        try #require(CupoGratisLogica.calendario(zona).date(from: DateComponents(year: anio, month: mes, day: dia, hour: hora)))
    }

    /// `cuenta` nil = los datos en iCloud.
    private func cupo(_ http: CuentaDeMentira = .init(), cuenta: String?, defaults: UserDefaults? = nil,
                      ahora: @escaping () -> Date) throws -> CupoGratis {
        let base = try #require(URL(string: "https://gw.local"))
        return CupoGratis(defaults: defaults ?? makeIsolatedDefaults(prefix: "plan-gratis"), cuenta: { cuenta }, sesion: { "jwt-ana" },
                          cliente: CloudAccountClient(baseURL: base, urlSession: http), ahora: ahora)
    }

    // MARK: - AJU-07 · voz y fotos

    @Test("la primera foto y la primera nota de una cuenta gratis pasan; cuando el servidor dice que se acabaron, candado")
    func vozYFoto_hastaQueSeAcaban() throws {
        let hoy = try dia(2027, 1, 15)
        let guardado = makeIsolatedDefaults(prefix: "plan-gratis")
        let cupo = try cupo(cuenta: ana, defaults: guardado) { hoy }
        #expect(!cupo.agotada(.imageInput) && !cupo.agotada(.voiceInput))

        // Un corte de red no es quedarse sin prueba.
        cupo.anotarSiSeAgoto(URLError(.notConnectedToInternet), .imageInput)
        #expect(!cupo.agotada(.imageInput))

        // Sin poder leer la sesión, el servidor cuenta en el teléfono: que esa se acabara no gasta la de la cuenta.
        cupo.anotarSiSeAgoto(ProxyErrorMapper.trialExhaustedResponse(), .imageInput)
        #expect(!cupo.agotada(.imageInput))
        let enICloud = try self.cupo(cuenta: nil) { hoy }
        enICloud.anotarSiSeAgoto(ProxyErrorMapper.trialExhaustedResponse(), .imageInput)
        #expect(enICloud.agotada(.imageInput))

        cupo.anotarSiSeAgoto(ProxyErrorMapper.trialExhaustedResponse(of: "account"), .imageInput)
        #expect(cupo.agotada(.imageInput))
        #expect(!cupo.agotada(.voiceInput), "Las notas y las fotos se cuentan aparte.")
        // Sobrevive a cerrar la app, y no le toca a otra cuenta.
        #expect(try self.cupo(cuenta: ana, defaults: guardado) { hoy }.agotada(.imageInput))
        #expect(try !self.cupo(cuenta: "otra", defaults: guardado) { hoy }.agotada(.imageInput))
        cupo.olvidarLaCuenta()
        #expect(!cupo.agotada(.imageInput))
    }

    @Test("la puerta: voz y foto abiertas sin Pro; los resúmenes y Yala IA siguen siendo de Pro")
    func puerta_sinPro() {
        let puerta = FeatureGateService.shared
        guard !puerta.isProUser else { return }
        #expect(puerta.canAccess(.voiceInput) == !CupoGratis.shared.agotada(.voiceInput))
        #expect(puerta.canAccess(.imageInput) == !CupoGratis.shared.agotada(.imageInput))
        #expect(!puerta.canAccess(.chatAssistant) && !puerta.canAccess(.smartInsightsAI))
    }

    @Test("con la cuenta de Yala, la petición lleva su sesión solo en lo que tiene prueba; en iCloud, nunca")
    func cabeceras() async throws {
        let conCuenta = try cupo(cuenta: ana) { .now }
        for tarea in ProxyTask.allCases {
            let lleva = [.photoRead, .voiceTranscribe, .textParse].contains(tarea)
            #expect(await conCuenta.cabeceras(tarea) == (lleva ? ["X-Yala-User-Token": "jwt-ana"] : [:]), "\(tarea)")
        }
        #expect(try await cupo(cuenta: nil) { .now }.cabeceras(.photoRead).isEmpty)
        let fabrica = try leer("Yala/App/Services/ProxyClientFactory.swift")
        #expect(fabrica.contains("await CupoGratis.shared.cabeceras(task)"))
    }

    @Test("«5 de prueba» en la tabla es el tope que pone el servidor")
    func tabla_diceElTopeDelServidor() throws {
        let filas = OfertaProBeneficiosLogic.groups().flatMap(\.rows)
        let reglas = try leer("gateway/src/policy.ts")
        for (id, puerta, categoria) in [("voice", ProFeature.voiceInput, "voice"), ("image", .imageInput, "vision")] {
            let usos = try #require(puerta.freeTrialUses)
            #expect(filas.first { $0.id == id }?.free == .trial(usos))
            #expect(reglas.contains("\(categoria): { trial: \(usos),"), "\(categoria): el servidor da otra cifra")
        }
        #expect(OfertaProBeneficiosLogic.Mark.trial(5).spoken.contains("5"))
    }

    // MARK: - AJU-08 · una conciliación al mes

    private let cuentaA = UUID(), cuentaB = UUID()

    @Test("el ejemplo del ticket, sin cuenta: una en enero, otra en enero no, y en febrero sí")
    func conciliar_enICloud() async throws {
        var hoy = try dia(2027, 1, 15)
        let http = CuentaDeMentira()
        let cupo = try cupo(http, cuenta: nil) { hoy }
        let diciembre = CupoGratisLogica.clave(cuenta: cuentaA, desde: try dia(2026, 12, 1, hora: 0))
        let noviembre = CupoGratisLogica.clave(cuenta: cuentaA, desde: try dia(2026, 11, 1, hora: 0))
        #expect(await cupo.permiteConciliar(diciembre))
        await cupo.gastarConciliacion(diciembre)
        #expect(await cupo.permiteConciliar(diciembre), "Repetir el mismo período con otro PDF no gasta otra.")
        #expect(await !cupo.permiteConciliar(noviembre))
        hoy = try dia(2027, 2, 3)
        #expect(await cupo.permiteConciliar(noviembre))
        #expect(http.peticiones.isEmpty, "Con los datos en iCloud no se pregunta a nadie.")
    }

    @Test("con la cuenta, la que se gastó en la web cierra la del iPhone, y la del iPhone llega a la cuenta")
    func conciliar_conCuenta() async throws {
        let hoy = try dia(2027, 1, 15)
        let clave = CupoGratisLogica.clave(cuenta: cuentaA, desde: try dia(2026, 12, 1, hora: 0))
        let libre = #"{"estado":"libre","mes":"2027-01","clave":null,"vuelve":"2027-02-01"}"#
        let http = CuentaDeMentira([
            (200, #"{"estado":"usada","mes":"2027-01","clave":"otra|2026-12-01","vuelve":"2027-02-01"}"#),
            (200, libre), (200, #"{"estado":"usada","mes":"2027-01","clave":"\#(clave)","vuelve":"2027-02-01"}"#),
        ])
        #expect(await !(try cupo(http, cuenta: ana) { hoy }.permiteConciliar(clave)))
        let peticion = try #require(http.peticiones.first)
        #expect(peticion.url?.path == "/account/conciliacion" && peticion.httpMethod == "POST")
        #expect(peticion.value(forHTTPHeaderField: "Authorization") == "Bearer jwt-ana")
        #expect(peticion.value(forHTTPHeaderField: "X-Yala-Attest") == nil)
        #expect(try http.gastar(0) == nil, "Preguntar no gasta.")

        let cupo = try cupo(http, cuenta: ana) { hoy }
        #expect(await cupo.permiteConciliar(clave))
        await cupo.gastarConciliacion(clave)
        #expect(try http.gastar(2) == ["cuenta": cuentaA.uuidString.lowercased(), "periodo": "2026-12-01"])
        #expect(!cupo.cabeConciliar { $0 == "otra" })
    }

    @Test("sin red cuenta el teléfono, y lo gastado sube en la siguiente consulta")
    func conciliar_sinRed() async throws {
        let hoy = try dia(2027, 1, 15)
        let clave = CupoGratisLogica.clave(cuenta: cuentaB, desde: try dia(2026, 12, 21, hora: 0))
        let http = CuentaDeMentira()
        let cupo = try cupo(http, cuenta: ana) { hoy }
        #expect(await cupo.permiteConciliar(clave))
        await cupo.gastarConciliacion(clave)
        #expect(await !cupo.permiteConciliar("otra|2026-12-01"))
        #expect(try http.gastar(http.peticiones.count - 1)?["periodo"] == "2026-12-21")
        // Un servidor que todavía no tiene la ruta contesta 404: lo mismo.
        http.respuestas = [(404, "{}")]
        #expect(await cupo.permiteConciliar(clave))
    }

    @Test("el mes y el día son los de la persona, y la clave es la que escribe la web")
    func claveYMes() throws {
        let casiFebrero = try dia(2027, 1, 31, hora: 22, zona: lima)
        #expect(CupoGratisLogica.mes(casiFebrero, zona: lima) == "2027-01")
        #expect(CupoGratisLogica.mes(casiFebrero, zona: TimeZone(identifier: "Asia/Tokyo") ?? .gmt) == "2027-02")
        let id = try #require(UUID(uuidString: "AAAAAAAA-0000-4000-8000-000000000001"))
        #expect(CupoGratisLogica.clave(cuenta: id, desde: try dia(2026, 12, 1, hora: 0, zona: lima), zona: lima)
                    == "aaaaaaaa-0000-4000-8000-000000000001|2026-12-01")
        #expect(CupoGratisLogica.dia(CupoGratisLogica.vuelve(try dia(2026, 12, 31, zona: lima), zona: lima), zona: lima) == "2027-01-01")
    }

    private func leer(_ ruta: String) throws -> String {
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8)
    }
}
