//
//  ProxyTaskHeaderTests.swift
//  YalaTests
//
//  Sesión 2 del gateway de IA: cada llamada dice qué tarea pide (`X-Yala-Task`), y con eso el gateway elige modelo,
//  parámetros y cubo de cuota. Lo que fija, con la petición que sale DE VERDAD por el SDK (una `URLSession` con un
//  `URLProtocol` que la captura en vez de mandarla):
//
//  1. Cada servicio manda SU tarea y el cubo de esa tarea.
//  2. La foto sube reducida al lado mayor que aprovecha el modelo (paso 6), con su prompt de divisas (paso 6 bis).
//  3. La voz manda el idioma elegido.
//  4. Ningún servicio se quedó con la factoría vieja (`category:`): lo cubre un escaneo del código.
//

import Foundation
import ImageIO
import OpenAI
import SwiftData
import Testing
import UIKit
import UniformTypeIdentifiers
@testable import Yala

/// Captura cada petición y contesta como el gateway: transcripción con texto, chat con un JSON vacío.
final class CapturingURLProtocol: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var captured: [URLRequest] = []
    nonisolated(unsafe) static var bodies: [Data] = []
    private static let lock = NSLock()

    static func reset() {
        lock.lock(); defer { lock.unlock() }
        captured = []
        bodies = []
    }

    static func snapshot() -> [(request: URLRequest, body: Data)] {
        lock.lock(); defer { lock.unlock() }
        return Array(zip(captured, bodies))
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        var body = request.httpBody ?? Data()
        if body.isEmpty, let stream = request.httpBodyStream {
            stream.open()
            var buffer = [UInt8](repeating: 0, count: 64 * 1024)
            while stream.hasBytesAvailable {
                let n = stream.read(&buffer, maxLength: buffer.count)
                if n <= 0 { break }
                body.append(buffer, count: n)
            }
            stream.close()
        }
        Self.lock.lock()
        Self.captured.append(request)
        Self.bodies.append(body)
        Self.lock.unlock()

        let isAudio = request.url?.path.hasSuffix("/audio/transcriptions") ?? false
        let json = isAudio
            ? #"{"text":"taxi doce soles"}"#
            : #"{"id":"x","object":"chat.completion","created":1,"model":"stub","choices":[{"index":0,"message":{"role":"assistant","content":"{}"},"finish_reason":"stop"}],"usage":{"prompt_tokens":1,"completion_tokens":1,"total_tokens":2}}"#
        let response = HTTPURLResponse(url: request.url ?? URL(fileURLWithPath: "/"), statusCode: 200, httpVersion: nil, headerFields: ["Content-Type": "application/json"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(json.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

@MainActor
@Suite(.serialized)
struct ProxyTaskHeaderTests {

    private static func stubSession() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [CapturingURLProtocol.self]
        return URLSession(configuration: config)
    }

    /// Corre `body` con el transporte de prueba y devuelve las peticiones que salieron. Los servicios llaman con
    /// `try?` a propósito: la respuesta de prueba es un JSON vacío que su parser rechaza, y lo que se mira es la PETICIÓN.
    private func capture(_ body: () async -> Void) async -> [(request: URLRequest, body: Data)] {
        CapturingURLProtocol.reset()
        ProxyClientFactory.testTransport = ("test-token", Self.stubSession())
        defer { ProxyClientFactory.testTransport = nil }
        await body()
        return CapturingURLProtocol.snapshot()
    }

    private func expectTask(_ sent: [(request: URLRequest, body: Data)], _ task: ProxyTask, sourceLocation: SourceLocation = #_sourceLocation) {
        #expect(!sent.isEmpty, "no salió ninguna petición", sourceLocation: sourceLocation)
        for item in sent {
            #expect(item.request.value(forHTTPHeaderField: "X-Yala-Task") == task.rawValue, sourceLocation: sourceLocation)
            #expect(item.request.value(forHTTPHeaderField: "X-Yala-Category") == task.category.rawValue, sourceLocation: sourceLocation)
            #expect(item.request.value(forHTTPHeaderField: "Authorization") == "Bearer test-token", sourceLocation: sourceLocation)
        }
    }

    // MARK: - El contrato con el gateway

    @Test("los nombres de tarea son los de TASKS del gateway, y cada una con su cubo")
    func taskNamesMatchTheGateway() throws {
        let tasksTS = try String(contentsOf: repoURL("gateway/src/ai/tasks.ts"), encoding: .utf8)
        for task in ProxyTask.allCases {
            // `"photo.read": { category: "vision", …`
            let line = try #require(tasksTS.components(separatedBy: "\n").first { $0.contains("\"\(task.rawValue)\": {") }, "\(task.rawValue) no está en TASKS")
            #expect(line.contains("category: \"\(task.category.rawValue)\""), "\(task.rawValue): el cubo de la app no es el del gateway")
            #expect(!line.contains("deducedOnly"), "\(task.rawValue) solo la deduce el gateway: con cabecera se ignoraría")
        }
        #expect(ProxyTask.allCases.count == 20)
    }

    @Test("cada tarea sale por el SDK con su X-Yala-Task, su cubo y el token")
    func everyTaskLeavesWithItsHeader() async throws {
        for task in ProxyTask.allCases {
            let sent = await capture {
                do {
                    let client = try await ProxyClientFactory.makeOpenAI(task: task)
                    if task == .voiceTranscribe {
                        _ = try await client.audioTranscriptions(query: .init(file: Data([1, 2, 3]), fileType: .m4a, model: .whisper_1))
                    } else {
                        _ = try await client.chats(query: .init(messages: [.user(.init(content: .string("hola")))], model: .gpt4_1_mini))
                    }
                } catch {
                    Issue.record("\(task.rawValue): \(error)")
                }
            }
            expectTask(sent, task)
        }
    }

    // MARK: - Cabeceras extra (camino ampliado de Yala IA en la nube)

    @Test("las cabeceras extra se AÑADEN y nunca pisan el token, la tarea ni el cubo")
    func extraHeadersNeverOverrideTheTaskHeaders() {
        let headers = ProxyClientFactory.headers(
            token: "t",
            task: .chatAnswer,
            extraHeaders: ["X-Yala-Task": "chat.explore", "Authorization": "Bearer otro", "X-Yala-Category": "vision", "X-Yala-User-Token": "jwt"]
        )
        #expect(headers == ["Authorization": "Bearer t", "X-Yala-Task": "chat.answer", "X-Yala-Category": "chat", "X-Yala-User-Token": "jwt"])
    }

    @Test("chat.explore sale con el JWT del usuario, la zona y 30 s de espera")
    func chatExploreLeavesWithItsHeaders() async {
        let route = YalaIAChatRoute.cloudExplore(userToken: "jwt-supabase", timeZone: "America/Lima")
        let sent = await capture {
            do {
                let client = try await ProxyClientFactory.makeOpenAI(task: route.task, extraHeaders: route.extraHeaders, timeout: route.timeout)
                _ = try await client.chats(query: .init(messages: [.user(.init(content: .string("hola")))], model: .gpt4_1_mini))
            } catch {
                Issue.record("chat.explore: \(error)")
            }
        }
        expectTask(sent, .chatExplore)
        for item in sent {
            #expect(item.request.value(forHTTPHeaderField: "X-Yala-User-Token") == "jwt-supabase")
            #expect(item.request.value(forHTTPHeaderField: "X-Yala-Time-Zone") == "America/Lima")
            #expect(item.request.timeoutInterval == 30)
        }
    }

    @Test("la ruta de siempre sale EXACTAMENTE como antes: chat.answer, sin cabeceras nuevas, 20 s")
    func standardRouteLeavesAsBefore() async {
        let route = YalaIAChatRoute.standard
        let sent = await capture {
            do {
                let client = try await ProxyClientFactory.makeOpenAI(task: route.task, extraHeaders: route.extraHeaders, timeout: route.timeout)
                _ = try await client.chats(query: .init(messages: [.user(.init(content: .string("hola")))], model: .gpt4_1_mini))
            } catch {
                Issue.record("chat.answer: \(error)")
            }
        }
        expectTask(sent, .chatAnswer)
        for item in sent {
            #expect(item.request.value(forHTTPHeaderField: "X-Yala-User-Token") == nil)
            #expect(item.request.value(forHTTPHeaderField: "X-Yala-Time-Zone") == nil)
            #expect(item.request.timeoutInterval == 20)
        }
        #expect(ProxyClientFactory.headers(token: "t", task: .chatAnswer).count == 3)
    }

    // MARK: - Servicio a servicio

    @Test("foto: photo.read, reducida al lado mayor del gateway y con la regla del «$» del usuario")
    func photoRead() async throws {
        // Una «foto» de 4032×3024 px, como la cámara de un iPhone.
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let photo = UIGraphicsImageRenderer(size: CGSize(width: 4032, height: 3024), format: format).image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 4032, height: 3024))
        }
        let sent = await capture {
            _ = try? await ImageVisionService().analyze(image: photo, currency: VisionCurrencyContext(mainCurrency: "MXN", accountCurrencies: ["MXN"]))
        }
        expectTask(sent, .photoRead)
        let body = try #require(sent.first?.body)
        let json = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        let messages = try #require(json["messages"] as? [[String: Any]])
        let system = try #require(messages.first?["content"] as? String)
        #expect(system.contains("\"$\" symbol alone → \"MXN\""))
        let parts = try #require(messages.last?["content"] as? [[String: Any]])
        let url = try #require((parts.first { $0["type"] as? String == "image_url" }?["image_url"] as? [String: Any])?["url"] as? String)
        let b64 = try #require(url.components(separatedBy: "base64,").last)
        let jpeg = try #require(Data(base64Encoded: b64))
        let image = try #require(UIImage(data: jpeg))
        let longest = max(image.size.width * image.scale, image.size.height * image.scale)
        #expect(longest == CGFloat(PhotoUploadSizing.defaultMaxEdge), "la foto subió a \(longest) px")
    }

    /// La foto sale sin sus metadatos (decisión de Lola, 2026-10-12, y la política de privacidad lo promete): ni GPS, ni
    /// fecha, ni cámara, ni orientación. Se mira el JPEG que va DE VERDAD en la petición, en las dos ramas de
    /// `uploadJPEG`: la foto pequeña, que antes subía con `jpegData` sin redibujar, y la grande, que se reduce.
    @Test("foto: el JPEG enviado no lleva GPS ni EXIF de la cámara", arguments: [800, 4032])
    func photoReadStripsMetadata(width: Int) async throws {
        let original = try cameraJPEG(width: width, height: width * 3 / 4)
        // Control: la foto de partida SÍ lleva lo que tiene que desaparecer.
        let before = try properties(of: original)
        #expect(before["{GPS}"] != nil && before["{TIFF}"] != nil)
        #expect((before["{Exif}"] as? [String: Any])?["DateTimeOriginal"] != nil)
        let photo = try #require(UIImage(data: original))

        let sent = await capture {
            _ = try? await ImageVisionService().analyze(image: photo, currency: VisionCurrencyContext(mainCurrency: "PEN", accountCurrencies: ["PEN"]))
        }
        let body = try #require(sent.first?.body)
        let json = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        let messages = try #require(json["messages"] as? [[String: Any]])
        let parts = try #require(messages.last?["content"] as? [[String: Any]])
        let url = try #require((parts.first { $0["type"] as? String == "image_url" }?["image_url"] as? [String: Any])?["url"] as? String)
        let b64 = try #require(url.components(separatedBy: "base64,").last)
        let jpeg = try #require(Data(base64Encoded: b64))

        let after = try properties(of: jpeg)
        #expect(after["{GPS}"] == nil, "el JPEG enviado lleva GPS: \(after)")
        #expect(after["{TIFF}"] == nil, "el JPEG enviado lleva un bloque TIFF (marca, modelo u orientación): \(after)")
        #expect(after["{ExifAux}"] == nil && after["{MakerApple}"] == nil && after["{IPTC}"] == nil)
        #expect(after["Orientation"] == nil, "el JPEG enviado lleva orientación: \(after)")
        // ImageIO escribe siempre un `{Exif}` con el tamaño en píxeles; nada más de la foto puede quedar ahí.
        let exifKeys = Set(((after["{Exif}"] as? [String: Any]) ?? [:]).keys)
        #expect(exifKeys.isSubset(of: ["PixelXDimension", "PixelYDimension"]), "EXIF de la foto en el envío: \(exifKeys)")
    }

    /// Un JPEG como los que salen de Fotos: con ubicación, fecha, objetivo, marca, modelo y orientación.
    private func cameraJPEG(width: Int, height: Int) throws -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let pixels = UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format).image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
        let cgImage = try #require(pixels.cgImage)
        let data = NSMutableData()
        let destination = try #require(CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil))
        let metadata: [CFString: Any] = [
            kCGImagePropertyOrientation: 6,
            kCGImagePropertyGPSDictionary: [
                kCGImagePropertyGPSLatitude: 12.0464, kCGImagePropertyGPSLatitudeRef: "S",
                kCGImagePropertyGPSLongitude: 77.0428, kCGImagePropertyGPSLongitudeRef: "W",
            ],
            kCGImagePropertyExifDictionary: [
                kCGImagePropertyExifDateTimeOriginal: "2026:10:12 10:00:00",
                kCGImagePropertyExifLensModel: "iPhone 17 Pro back triple camera",
            ],
            kCGImagePropertyTIFFDictionary: [kCGImagePropertyTIFFMake: "Apple", kCGImagePropertyTIFFModel: "iPhone 17 Pro"],
        ]
        CGImageDestinationAddImage(destination, cgImage, metadata as CFDictionary)
        #expect(CGImageDestinationFinalize(destination))
        return data as Data
    }

    private func properties(of jpeg: Data) throws -> [String: Any] {
        let source = try #require(CGImageSourceCreateWithData(jpeg as CFData, nil))
        return try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any])
    }

    @Test("leer una nota: text.parse, con JSON estricto y las divisas del usuario en el prompt")
    func textParse() async throws {
        let sent = await capture {
            _ = try? await TranscriptionParserService().parseMultiple(
                text: "taxi 12", expenseSubcategories: ["Taxi"], incomeSubcategories: [],
                currency: ParserCurrencyContext(mainCurrency: "ARS", accountCurrencies: ["ARS"])
            )
        }
        expectTask(sent, .textParse)
        let raw = try #require(sent.first?.body)
        let body = try #require(try JSONSerialization.jsonObject(with: raw) as? [String: Any])
        let format = try #require(body["response_format"] as? [String: Any], "la petición del parser salió sin response_format")
        #expect(format["type"] as? String == "json_schema")
        #expect((format["json_schema"] as? [String: Any])?["strict"] as? Bool == true)
        let system = try #require(((body["messages"] as? [[String: Any]])?.first)?["content"] as? String)
        #expect(system.contains("La divisa principal del usuario es ARS"))
    }

    @Test("transcribir: voice.transcribe con el idioma elegido")
    func voiceTranscribe() async throws {
        let sent = await capture {
            _ = try? await VoiceTranscriptionService().transcribe(audioData: Data([1, 2, 3]), language: .japanese, keywords: ["ローソン", "Suica"])
        }
        expectTask(sent, .voiceTranscribe)
        let multipart = String(decoding: try #require(sent.first?.body), as: UTF8.self)
        #expect(multipart.contains("name=\"language\"\r\n\r\nja"))
        // Los términos del usuario viajan en `prompt`, uno por línea; el gateway decide si el modelo los usa.
        #expect(multipart.contains("name=\"prompt\"\r\n\r\nローソン\nSuica"))
    }

    @Test("clasificar el mensaje del chat: chat.intent")
    func chatIntent() async throws {
        try #require(NetworkMonitor.shared.isConnected, "sin red el clasificador no llama: va por regex")
        let sent = await capture {
            _ = await ChatIntentClassifierService.shared.classify(text: "ayer gasté 45 en el mercado")
        }
        expectTask(sent, .chatIntent)
    }

    @Test("reescribir sugerencias: chat.rewrite")
    func chatRewrite() async throws {
        try #require(NetworkMonitor.shared.isConnected)
        // «Starbucks» no está en la lista del usuario: la sugerencia es inválida y se manda a reescribir.
        let invalid = ChatSuggestion(text: "¿Cuánto gasté en Starbucks?", icon: "cup.and.saucer", type: .topMerchant)
        let whitelist = SuggestionsRewriterService.Whitelist(categories: ["Comida"], subcategories: [], budgets: [], tags: [], merchants: [])
        let sent = await capture {
            _ = try? await SuggestionsRewriterService.shared.process(suggestions: [invalid], whitelist: whitelist, language: "es-PE", minItems: 1)
        }
        expectTask(sent, .chatRewrite)
    }

    @Test("tarjetas de Insights: insights.cards")
    func insightsCards() async {
        let sent = await capture {
            _ = try? await InsightsLLMService().generateInsights(aggregatedData: ["locale": "es"], cacheKey: "test-\(UUID().uuidString)")
        }
        expectTask(sent, .insightsCards)
    }

    @Test("comentario del flujo de caja: insights.cashflow")
    func insightsCashflow() async {
        let projection = CashFlowProjection(months: [], startingBalance: 100, totalProjectedIncome: 50, totalProjectedExpense: 20, totalProjectedNet: 30)
        let sent = await capture {
            _ = try? await InsightsLLMService().generateCashFlowInsight(projection: projection, currencyCode: "PEN")
        }
        expectTask(sent, .insightsCashflow)
    }

    @Test("comentario de desviaciones: insights.deviation")
    func insightsDeviation() async {
        let sent = await capture {
            _ = try? await InsightsLLMService().generateDeviationInsight(deviations: [(name: "Comida", planned: 100, actual: 150, excess: 50)], currencyCode: "PEN")
        }
        expectTask(sent, .insightsDeviation)
    }

    @Test("sugerencias de presupuestos: budgets.suggest (Pro, cubo insights)")
    func budgetsSuggest() async {
        let peticion = PresupuestosIAPeticion(language: "es-PE", currency: "PEN", candidates: [
            .init(id: "a-1", kind: "ajuste", name: "Comida fuera", amount: 1050, currentLimit: 900,
                  monthlyTotals: [1000, 1100], merchants: nil),
        ])
        let sent = await capture {
            _ = try? await InsightsLLMService().generateBudgetSuggestions(peticion)
        }
        expectTask(sent, .budgetsSuggest)
        #expect(ProxyTask.budgetsSuggest.category == .insights)
    }

    // MARK: - Ningún servicio con la factoría vieja

    /// Las tres llamadas que no se pueden lanzar sin montar media app (el chat con su contexto, las sugerencias con su
    /// caché del día y Tendencias con su entrada) se fijan aquí por su cuerpo: cada función pide SU tarea. Y nadie más
    /// llama a la factoría sin tarea.
    @Test("cada función pide su tarea (y nadie usa ya `category:`)")
    func everyCallSiteNamesItsTask() throws {
        let expected: [(file: String, function: String, task: String)] = [
            ("Yala/App/Services/ImageVision/ImageVisionService.swift", "func analyze(", ".photoRead"),
            ("Yala/Services/Chat/ChatIntentClassifierService.swift", "func classify(", ".chatIntent"),
            ("Yala/App/Services/ChatSuggestionsLLMService.swift", "private func generate(", ".chatSuggestions"),
            ("Yala/Services/ChatAssistantService.swift", "func processQuestion(", ".chatAnswer"),
            ("Yala/App/Services/SuggestionsRewriterService.swift", "func process(", ".chatRewrite"),
            ("Yala/Services/TranscriptionParserService.swift", "func parseMultiple(", ".textParse"),
            // La transcripción recibe la tarea: `.voiceTranscribe` por defecto, `.receiptTranscribe` desde el recibo de un
            // grupo (las dos líneas de abajo del bucle lo fijan).
            ("Yala/Services/VoiceTranscriptionService.swift", "func transcribe(", "task"),
            ("Yala/Services/InsightsLLMService.swift", "func generateInsights(", ".insightsCards"),
            ("Yala/Services/InsightsLLMService.swift", "func generateCashFlowInsight(", ".insightsCashflow"),
            ("Yala/Services/InsightsLLMService.swift", "func generateDeviationInsight(", ".insightsDeviation"),
            ("Yala/Services/TrendsAIService.swift", "func generate(", ".trendsSummary"),
            ("Yala/Services/AntExpensesAIService.swift", "func generate(", ".insightsAnts"),
            ("Yala/App/Services/ReceiptSplitService.swift", "func readPhoto(", ".receiptPhoto"),
            ("Yala/App/Services/ReceiptSplitService.swift", "func readNote(", ".receiptVoice"),
            ("Yala/App/Services/BandejaIAServicio.swift", "static func pedir(", ".inboxEnrich"),
            ("Yala/Services/InsightsLLMService.swift", "func generateBudgetSuggestions(", ".budgetsSuggest"),
            ("Yala/App/Services/ConciliadorIAServicio.swift", "static func pedir(", ".statementMatch"),
        ]
        for item in expected {
            let source = try String(contentsOf: repoURL(item.file), encoding: .utf8)
            let start = try #require(source.range(of: item.function), "\(item.file): no encuentro \(item.function)")
            // El cuerpo hasta la siguiente función: la llamada a la factoría tiene que caer dentro.
            let rest = source[start.upperBound...]
            let next = rest.range(of: "\n    func ") ?? rest.range(of: "\n    private func ") ?? rest.range(of: "\n    static func ")
            let body = next.map { rest[..<$0.lowerBound] } ?? rest
            #expect(body.contains("ProxyClientFactory.makeOpenAI(task: \(item.task))"), "\(item.function) en \(item.file) no pide \(item.task)")
        }
        let voice = try String(contentsOf: repoURL("Yala/Services/VoiceTranscriptionService.swift"), encoding: .utf8)
        #expect(voice.contains("task: ProxyTask = .voiceTranscribe"), "la transcripción de personal dejó de ser voice.transcribe por defecto")
        // Desde el 2026-11-16 la voz de Grupos vive en su motor común (Voz y el micrófono de Yala IA): las dos transcripciones.
        let receiptEngine = try String(contentsOf: repoURL("Yala/App/Views/Groups/Captura/GroupCaptureModel.swift"), encoding: .utf8)
        #expect(receiptEngine.components(separatedBy: "task: .receiptTranscribe").count - 1 == 2,
                "la nota del recibo gastaría la prueba de voz de personal")
        let roots = ["Yala", "YalaShare", "YalaWidgets"]
        var offenders: [String] = []
        let fm = FileManager.default
        for root in roots {
            guard let walker = fm.enumerator(at: repoURL(root), includingPropertiesForKeys: nil) else { continue }
            for case let url as URL in walker where url.pathExtension == "swift" {
                let text = try String(contentsOf: url, encoding: .utf8)
                if text.contains("makeOpenAI(category:") { offenders.append(url.lastPathComponent) }
            }
        }
        #expect(offenders.isEmpty, "siguen con la factoría sin tarea: \(offenders)")
    }

    private func repoURL(_ relative: String) -> URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent(relative)
    }
}
