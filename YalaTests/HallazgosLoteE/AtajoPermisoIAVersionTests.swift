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

    // MARK: - Lote nocturno A de 2.3.1: todo `Yala/`

    /// Los únicos sitios que pueden leer el «aceptado» suelto, sin la versión del texto, y cuántas veces. **Esta lista solo
    /// baja**: una entrada que mande datos a la IA pasa por `hasCurrentAIDataConsent` /
    /// `AIConsentRevision.hasCurrentProcessingConsent`, nunca por aquí.
    static let soloEnsenanOGuardan: [String: (veces: Int, motivo: String)] = [
        "Yala/App/Services/AppPreferences.swift": (12, "La preferencia misma: la guarda, la recarga, la apaga sin voz ni foto y define la comprobación con versión."),
        "Yala/App/Theme/ViewModifiers.swift": (3, "El aviso «Yala lo apunta por ti»: escribe la aceptación junto con la versión vigente."),
        "Yala/App/Views/Settings/AIPrivacySettingsView.swift": (6, "El interruptor de Ajustes: enseña si se aceptó alguna vez y lo retira."),
        "Yala/App/AppBootstrapper.swift": (1, "La semilla de XCUITest `-uitest-ai-consent`: escribe aceptado y versión."),
        "Yala/App/Views/Image/CuentaSolaAlLeer/CuentaSolaReglasHoja.swift": (1, "Decide si vuelve a preguntar a quien aceptó una versión vieja: lee aceptado, versión y última pregunta."),
        "Yala/Utils/DataWipeService.swift": (1, "El borrado de datos retira la clave."),
        "Yala/Services/CloudSync/AIConsentAccountSync.swift": (1, "Lleva el permiso entre el teléfono y la cuenta junto con su versión; no manda nada a la IA (YAL-861).")
    ]

    @Test func ningunaEntradaDeLaIALeeElPermisoSinSuVersion() throws {
        let repo = URL(fileURLWithPath: "\(#filePath)")
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let raiz = repo.appending(path: "Yala")
        let enumerator = try #require(FileManager.default.enumerator(at: raiz, includingPropertiesForKeys: nil))
        var lecturas: [String: Int] = [:]
        for case let url as URL in enumerator where url.pathExtension == "swift" {
            let codigo = LoteERepo.codeOnly(try String(contentsOf: url, encoding: .utf8))
            let veces = codigo.components(separatedBy: "aiDataConsentAccepted").count - 1
            guard veces > 0 else { continue }
            let relativo = String(url.path.dropFirst(repo.path.count + 1))
            lecturas[relativo] = veces
        }
        #expect(lecturas.count >= 3, "El escaneo no encontró nada: ¿cambió la ruta de `Yala/`?")
        for (fichero, veces) in lecturas.sorted(by: { $0.key < $1.key }) {
            guard let permitido = Self.soloEnsenanOGuardan[fichero] else {
                Issue.record("\(fichero) lee `aiDataConsentAccepted` sin la versión del texto (\(veces) vez/veces). Si manda datos a la IA, usa `hasCurrentAIDataConsent`; si solo enseña, añádelo a la lista con su motivo.")
                continue
            }
            #expect(veces <= permitido.veces, "\(fichero) suma lecturas del permiso sin versión: \(veces) > \(permitido.veces).")
            #expect(veces >= permitido.veces, "\(fichero) bajó a \(veces): baja también su excepción.")
        }
        for fichero in Self.soloEnsenanOGuardan.keys where lecturas[fichero] == nil {
            Issue.record("\(fichero) ya no lee el permiso suelto: quítalo de la lista.")
        }
    }
}
