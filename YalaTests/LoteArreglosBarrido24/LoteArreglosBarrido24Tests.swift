//
//  LoteArreglosBarrido24Tests.swift
//  YalaTests
//
//  Lote de arreglos pequeños del barrido final de 2.3.1, para 2.4 (7-dic-2026).
//   - H1: la espera del cierre de sesión a iCloud tiene techo de RELOJ, no solo de siestas.
//   - H3: sin nombre propio, el título del Panel no mezcla idiomas («Usuario's Panel»).
//

import Foundation
import Testing
@testable import Yala

@Suite("Lote barrido 2.4 · H1 · la espera del export tiene techo de reloj")
@MainActor
struct CierreSesionEsperaConTechoDeRelojTests {

    typealias Gate = PrivateSignOutExportGateLogic

    /// Un reloj falso que avanza con cada recuento lento y con cada siesta, como en una máquina cargada.
    final class RelojFalso {
        var ahora: Double = 0
    }

    @Test("con un recuento que tarda 2 s, el aviso llega a los 45 s de reloj y no a los 135")
    func recuentoLento_seCortaPorReloj() async {
        let reloj = RelojFalso()
        var vueltas = 0
        let verdict = await Gate.awaitConfirmedExport(
            budgetSeconds: 45, pollIntervalSeconds: 1,
            pendingCount: { reloj.ahora += 2; return 3 },
            sleep: { segundos in reloj.ahora += segundos; vueltas += 1; return true },
            monotonicSeconds: { reloj.ahora })
        #expect(verdict == .stalled(pendingCount: 3))
        // Cada vuelta cuesta 3 s de reloj (2 de recuento + 1 de siesta): el techo cae en la vuelta 15, con el último
        // recuento ya hecho. Solo con las siestas habrían sido 45 vueltas y 137 s.
        #expect(reloj.ahora <= 45 + 3, "el aviso tardó \(reloj.ahora) s de reloj")
        #expect(vueltas == 15)
    }

    @Test("con siestas falsas y el reloj quieto, sigue contando lo dormido (los tests no esperan)")
    func relojQuieto_cuentaLasSiestas() async {
        var dormido = 0.0
        let verdict = await Gate.awaitConfirmedExport(
            budgetSeconds: 5, pollIntervalSeconds: 1,
            pendingCount: { 1 },
            sleep: { segundos in dormido += segundos; return true },
            monotonicSeconds: { 0 })
        #expect(verdict == .stalled(pendingCount: 1))
        #expect(dormido == 5)
    }

    @Test("el export que confirma a tiempo sigue saliendo por `.proceed`, aunque el reloj corra")
    func confirmaATiempo_procede() async {
        let reloj = RelojFalso()
        var cuentas: [Int?] = [2, 1, 0]
        let verdict = await Gate.awaitConfirmedExport(
            budgetSeconds: 45, pollIntervalSeconds: 1,
            pendingCount: { reloj.ahora += 2; return cuentas.isEmpty ? 0 : cuentas.removeFirst() },
            sleep: { segundos in reloj.ahora += segundos; return true },
            monotonicSeconds: { reloj.ahora })
        #expect(verdict == .proceed)
    }

    @Test("el reloj de producción es monotónico y avanza")
    func relojDeProduccion_avanza() async throws {
        let antes = Gate.liveMonotonicSeconds()
        try await Task.sleep(for: .milliseconds(20))
        let despues = Gate.liveMonotonicSeconds()
        #expect(despues > antes)
    }
}

@Suite("Lote barrido 2.4 · H3 · el título del Panel sin nombre propio")
struct TituloDelPanelSinNombreTests {

    private static let idiomas = ["de", "en", "en-GB", "es", "es-419", "es-AR", "es-ES", "fr", "it", "ja", "nl", "pl",
                                  "pt", "pt-BR", "pt-PT", "zh-Hans"]

    private func tabla(_ idioma: String) throws -> [String: String] {
        let path = try #require(Bundle.main.path(forResource: "Localizable", ofType: "strings", inDirectory: nil,
                                                 forLocalization: idioma), "Falta Localizable.strings de \(idioma)")
        return try #require(NSDictionary(contentsOfFile: path) as? [String: String])
    }

    private func titulo(_ nombre: String, idioma: String) throws -> String {
        let t = try tabla(idioma)
        let conNombre = try #require(t["panel.title"])
        let sinNombre = try #require(t["tab.panel"])
        let relleno = try #require(t["profile.defaultName"])
        let nombrePropio = AppPreferences.panelTitleName(userName: nombre, placeholders: ["Usuario", relleno])
        return nombrePropio.map { String(format: conNombre, $0) } ?? sinNombre
    }

    @Test("sin nombre, el título no dice «Usuario» en ningún idioma", arguments: idiomas)
    func sinNombre_noDiceUsuario(idioma: String) throws {
        let pestana = try tabla(idioma)["tab.panel"]
        for guardado in ["Usuario", "  usuario ", "", "   "] {
            let texto = try titulo(guardado, idioma: idioma)
            #expect(!texto.localizedCaseInsensitiveContains("usuario"), "\(idioma) · «\(guardado)» → \(texto)")
            #expect(texto == pestana, "\(idioma) · sin nombre tiene que ser la pestaña a secas")
        }
    }

    @Test("el «Usuario» del propio idioma tampoco cuenta como nombre", arguments: idiomas)
    func rellenoDelIdioma_noEsNombre(idioma: String) throws {
        let t = try tabla(idioma)
        let relleno = try #require(t["profile.defaultName"])
        #expect(try titulo(relleno, idioma: idioma) == t["tab.panel"])
    }

    @Test("con nombre, el título es el de siempre", arguments: idiomas)
    func conNombre_igualQueAntes(idioma: String) throws {
        let formato = try #require(try tabla(idioma)["panel.title"])
        #expect(try titulo("Jürgen Schmidt", idioma: idioma) == String(format: formato, "Jürgen Schmidt"))
    }

    @Test("el Panel monta su título con esa función y no con el nombre a pelo")
    func cableado_delPanel() throws {
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let fuente = try String(contentsOf: raiz.appendingPathComponent("Yala/App/Views/Panel/PanelView.swift"),
                                encoding: .utf8)
        #expect(fuente.contains(".navigationTitle(showInlineTitle ? panelInlineTitle : \"\")"))
        #expect(!fuente.contains("L10n.Panel.title(appPreferences.userName)"))
        #expect(fuente.contains("return name.map { L10n.Panel.title($0) } ?? L10n.Tab.panel"))
        #expect(fuente.contains("AppPreferences.panelTitleName(userName: appPreferences.userName,"))
    }
}
