//
//  SentryFluidezTests.swift
//  YalaTests
//
//  Sentry sin costo de fluidez (decisión de Jürgen del 6-dic-2026: «prefiero que la aplicación fluya bien a tener un
//  análisis de errores tan intenso»). Medido en TestFlight 2.3.1 (2): registrar cada toque era ~10 % de cada tirón al
//  cambiar de pestaña, y el vigilante de cuelgues despertaba la app ~124 veces por segundo, también en reposo.
//
//  Se fija sobre las `Options` reales del SDK, configuradas por la misma función que usa el arranque
//  (`ErrorReportingService.configure`): qué queda apagado y que el aviso de caídas sigue encendido.
//

import Foundation
import Sentry
import Testing

@testable import Yala

@Suite("Sentry · sin costo de fluidez")
struct SentryFluidezTests {

    private static let dsn = "https://0123456789abcdef0123456789abcdef@o1.ingest.sentry.io/1"
    private static let environments = ["production", "testflight", "development", "debug"]

    private func configured(_ environment: String) -> Options {
        let options = Options()
        ErrorReportingService.configure(options, dsn: Self.dsn, environment: environment)
        return options
    }

    @Test("ni enganche a cada toque ni rastros de interacción, en ningún entorno", arguments: environments)
    func noTouchHooks(environment: String) {
        let options = configured(environment)
        // El enganche (swizzling) es lo que intercepta cada toque y cada pantalla que aparece.
        #expect(!options.enableSwizzling)
        #expect(!options.enableUserInteractionTracing)
        #expect(!options.enableUIViewControllerTracing)
        #expect(!options.enableNetworkBreadcrumbs)
    }

    @Test("ni vigilante de cuelgues ni «la cerró por memoria», en ningún entorno", arguments: environments)
    func noMainThreadWatcher(environment: String) {
        let options = configured(environment)
        #expect(!options.enableAppHangTracking)
        #expect(!options.enableWatchdogTerminationTracking)
    }

    @Test("el contador de fotogramas no arranca", arguments: environments)
    func framesTrackerStaysOff(environment: String) {
        let options = configured(environment)
        // La misma regla que `SentryFramesTrackingIntegration` (Sentry 9.31): arranca el `CADisplayLink` si hay
        // rendimiento, vigilante de cuelgues o watchdog. Con los tres apagados no despierta la app en cada fotograma.
        let performanceDisabled = !options.enableAutoPerformanceTracing || !options.isTracingEnabled
        #expect(performanceDisabled)
        #expect(!options.enableAppHangTracking && !options.enableWatchdogTerminationTracking)
    }

    @Test("sin trazas, perfiles ni MetricKit", arguments: environments)
    func noPerformanceOrProfiling(environment: String) {
        let options = configured(environment)
        #expect(!options.isTracingEnabled)
        #expect(!options.enableAutoPerformanceTracing)
        #expect(!options.enableNetworkTracking)
        #expect(!options.enableFileIOTracing)
        #expect(!options.enableCoreDataTracing)
        #expect(!options.enableTimeToFullDisplayTracing)
        #expect(options.configureProfiling == nil)
        #expect(!options.enableMetricKit)
        #expect(!options.enableCaptureFailedRequests)
        #expect(!options.enableLogs)
        #expect(options.sessionReplay.sessionSampleRate == 0)
        #expect(options.sessionReplay.onErrorSampleRate == 0)
    }

    @Test("el aviso de caídas sigue encendido", arguments: environments)
    func crashReportingStaysOn(environment: String) {
        let options = configured(environment)
        #expect(options.dsn == Self.dsn)
        #expect(options.environment == environment)
        #expect(options.enableCrashHandler)
        #expect(options.attachStacktrace)
        // Sesiones (tasa sin caídas) y rastros de ciclo de vida y memoria: avisos del sistema, sin vigilar el hilo.
        #expect(options.enableAutoSessionTracking)
        #expect(options.enableAutoBreadcrumbTracking)
        #expect(!options.sendDefaultPii)
        #expect(!options.attachScreenshot)
        #expect(!options.attachViewHierarchy)
    }

    @Test("lo que sale sigue pasando por la limpieza")
    func eventsStillGoThroughTheScrub() throws {
        let options = configured("production")
        let beforeSend = try #require(options.beforeSend)
        let beforeBreadcrumb = try #require(options.beforeBreadcrumb)

        let event = Event(level: .error)
        event.message = SentryMessage(formatted: "Prueba: prueba@example.com pagó S/ 123.45")
        let user = User(userId: "6F9619FF-8B86-D011-B42D-00C04FC964FF")
        user.email = "ana.perez@gmail.com"
        event.user = user
        let sent = try #require(beforeSend(event))
        let text = try #require(sent.message?.formatted)
        #expect(!text.contains("prueba@example.com"))
        #expect(!text.contains("123.45"))
        #expect(sent.user?.email == nil)
        #expect(sent.user?.userId == "6F9619FF-8B86-D011-B42D-00C04FC964FF")

        let crumb = Breadcrumb(level: .info, category: "memory")
        crumb.message = "ana.perez@gmail.com"
        let kept = try #require(beforeBreadcrumb(crumb))
        #expect(kept.message?.contains("ana.perez@gmail.com") == false)
    }

    @Test("el arranque usa esta configuración y no ajusta nada fuera de ella")
    func startUsesTheConfiguration() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let source = try String(
            contentsOf: root.appendingPathComponent("Yala/Services/ErrorReporting/ErrorReportingService.swift"),
            encoding: .utf8
        )
        let code = source.split(separator: "\n", omittingEmptySubsequences: false)
            .map { line in line.range(of: "//").map { String(line[..<$0.lowerBound]) } ?? String(line) }
            .joined(separator: "\n")
        #expect(code.contains("SentrySDK.start { options in configure(options, dsn: dsn, environment: environment) }"))
        // Toda opción se fija dentro de `configure`: un `options.` fuera de ella escaparía a este test.
        let configureStart = try #require(code.range(of: "static func configure("))
        let configureEnd = try #require(code.range(of: "\n    }\n", range: configureStart.upperBound..<code.endIndex))
        let outside = String(code[..<configureStart.lowerBound]) + String(code[configureEnd.upperBound...])
        #expect(!outside.contains("options."))
        // El gancho de prueba que volvía a encender el vigilante se retiró con él.
        #expect(!code.contains("sentry-test-hang"))
    }
}
