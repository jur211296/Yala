//
//  AtajoPermisoIAVersionTests.swift
//  YalaTests
//
//  Lote E de hallazgos 2.3.1 · el atajo de gasto rápido (`QuickExpenseIntent`) miraba si el permiso de IA estaba
//  aceptado, pero no con qué versión del texto. Quien aceptó una versión anterior no ha visto lo que viaja hoy, así que
//  el texto dictado no puede salir del teléfono hasta que acepte la vigente: la misma comprobación que la voz, la foto y
//  la Bandeja (`AIConsentRevision.hasCurrentProcessingConsent`).
//

import Foundation
import Testing
@testable import Yala

/// Lectura del código fuente desde `YalaTests/HallazgosLoteE/` (dos carpetas por debajo de la raíz del repo).
enum LoteERepo {
    static func text(_ relativePath: String, file: StaticString = #filePath) throws -> String {
        let root = URL(fileURLWithPath: "\(file)")
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appending(path: relativePath), encoding: .utf8)
    }

    /// Sin líneas de comentario: documentar lo que el test prohíbe no puede ponerlo en rojo.
    static func codeOnly(_ source: String) -> String {
        source.split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }
}

@Suite("Lote E 2.3.1 · el atajo de gasto rápido exige el permiso de IA vigente")
@MainActor
struct AtajoPermisoIAVersionTests {

    private func defaults(accepted: Bool, version: Int?) -> UserDefaults {
        let defaults = makeIsolatedDefaults(prefix: "loteE.permisoIA")
        defaults.set(accepted, forKey: AppPreferences.Keys.aiDataConsentAccepted)
        if let version { defaults.set(version, forKey: AppPreferences.Keys.aiDataConsentVersion) }
        return defaults
    }

    /// Lo que hace el atajo: lee el permiso y se lo pasa al lector del texto. Devuelve cuántas veces llamó a la IA.
    private func remoteCalls(with defaults: UserDefaults) async -> Int {
        var calls = 0
        _ = await SiriNaturalEntryIntent.parseTransactions(
            "Gasté 25 en almuerzo",
            consentAccepted: AIConsentRevision.hasCurrentProcessingConsent(defaults)
        ) { _ in
            calls += 1
            return []
        }
        return calls
    }

    @Test func conElPermisoApagado_noLlamaALaIA() async {
        #expect(await remoteCalls(with: defaults(accepted: false, version: AIConsentRevision.processing)) == 0)
    }

    @Test func conElPermisoAceptadoEnUnaVersionVieja_noLlamaALaIA() async {
        // Aceptado antes de que existiera la versión (sin clave) y con una anterior a la vigente.
        #expect(await remoteCalls(with: defaults(accepted: true, version: nil)) == 0,
                "Aceptado sin versión: el texto salió del teléfono con un permiso que no vio lo de hoy.")
        #expect(await remoteCalls(with: defaults(accepted: true, version: AIConsentRevision.processing - 1)) == 0,
                "Aceptado con una versión vieja: el texto salió del teléfono.")
    }

    @Test func conElPermisoAceptadoEnLaVersionVigente_llamaALaIA() async {
        #expect(await remoteCalls(with: defaults(accepted: true, version: AIConsentRevision.processing)) == 1)
    }

    /// El cable: sin esta línea, los tres casos de arriba prueban el ayudante y no el atajo.
    @Test func elAtajoLeeElPermisoConSuVersion() throws {
        let source = LoteERepo.codeOnly(try LoteERepo.text("Yala/App/Intents/QuickExpenseIntent.swift"))
        #expect(source.contains("let aiConsentAccepted = AIConsentRevision.hasCurrentProcessingConsent()"))
        #expect(!source.contains("forKey: AppPreferences.Keys.aiDataConsentAccepted"),
                "El atajo vuelve a leer el «aceptado» suelto, sin la versión del texto.")
        #expect(source.contains("consentAccepted: route == .onDevice || aiConsentAccepted"))
    }
}
