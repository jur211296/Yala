//
//  Paridad3NavegacionBienvenidaTests.swift
//  YalaTests
//
//  El ojo de «Ocultar montos» tapa todos los montos de la app, como en Yala web (PANEL-38, YAL-882; decisión 9 de Jürgen
//  del 29-dic-2026). La máscara y la preferencia siguen en `AmountPrivacyTests`; aquí, hasta dónde llega.
//

import Foundation
import Testing
@testable import Yala

@MainActor
@Suite(.serialized)
struct Paridad3NavegacionBienvenidaTests {

    private static func prefs(ojoCerrado: Bool) throws -> AppPreferences {
        let defaults = try #require(testDefaults(suiteName: "Paridad3NavegacionBienvenida.\(UUID().uuidString)"))
        let prefs = AppPreferences(defaults: defaults)
        prefs.currencyDisplayFormat = .symbol
        prefs.panelAmountsHidden = ojoCerrado
        return prefs
    }

    // MARK: - El formato de los montos

    /// El ejemplo del ticket: ocultas y abres Registros. Las filas de Registros formatean con `currency`.
    @Test func ojoCerrado_tapaElFormatoQueUsanTodasLasPantallas() throws {
        let prefs = try Self.prefs(ojoCerrado: true)
        #expect(prefs.currency(-1_234.5, currencyCode: "PEN") == "S/ •••••")
        #expect(prefs.currency(80, currencyCode: "PEN", forceSign: true, isEstimate: true) == "≈ S/ •••••")
        #expect(prefs.number(-20_000) == AmountPrivacy.mask)
        #expect(prefs.currencyCompact(25_000, currencyCode: "PEN") == "S/ •••••")
        #expect(prefs.currencyHablada(80, currencyCode: "PEN") == L10n.Panel.amountHidden)
        // Sin signo delante del símbolo: diría de qué lado está.
        #expect(prefs.amountCashFlowCell(-9_999, currencyCode: "PEN") == "S/ •••••")
    }

    @Test func ojoAbierto_nadaCambia() throws {
        let prefs = try Self.prefs(ojoCerrado: false)
        for value in [0, -1_234.5, 25_000] {
            #expect(prefs.currency(value, currencyCode: "PEN") == prefs.currencySinTapar(value, currencyCode: "PEN"))
            #expect(prefs.number(value) == prefs.numberSinTapar(value))
        }
        #expect(!prefs.currencyCompact(25_000, currencyCode: "PEN").contains("•"))
        #expect(prefs.amountCashFlowCell(-9_999, currencyCode: "PEN").hasPrefix("-S/"))
    }

    /// Lo que se manda a otra persona, lo que se escribe y los ejemplos llevan su cifra con el ojo cerrado.
    @Test func sinTapar_llevaLaCifraConElOjoCerrado() throws {
        let prefs = try Self.prefs(ojoCerrado: true)
        #expect(!prefs.currencySinTapar(80, currencyCode: "PEN").contains("•"))
        #expect(!prefs.numberSinTapar(80).contains("•"))
    }

    /// En «solo grupos» no hay Panel ni ojo: quien los ocultó antes no tendría cómo volver a verlos.
    @Test func soloGrupos_noTapa() throws {
        let codigo = try Self.fuente("Yala/App/Services/AppPreferences+Formatting.swift")
        #expect(codigo.contains("panelAmountsHidden && !SessionState.shared.isGroupsFocusedShell"))
    }

    // MARK: - Un texto con importes dentro

    @Test(arguments: [
        ("Gastaste S/ 1,234.50 en Comida.", "Gastaste S/ ••••• en Comida."),
        ("Vas en US$80 y te quedan $ 20.", "Vas en US$ ••••• y te quedan $ •••••."),
        ("PEN -45.00 menos que en mayo", "PEN ••••• menos que en mayo"),
        ("Du hast 1.234,50 € ausgegeben", "Du hast ••••• € ausgegeben"),
        // Entre dos cifras no se sabe de cuál es la divisa: las dos.
        ("En 2026 S/ 1,200 en Comida", "En ••••• S/ ••••• en Comida"),
        ("Gastaste 1.234,50 € 3 veces", "Gastaste ••••• € ••••• veces"),
        ("≈ S/ 12.4k al cierre", "≈ S/ ••••• al cierre"),
    ])
    func texto_tapaCadaImporte_yDejaLaDivisa(original: String, esperado: String) {
        #expect(AmountPrivacy.masked(in: original) == esperado)
    }

    /// Las cifras que no son dinero se quedan: días, porcentajes, años y cuántos registros.
    @Test(arguments: ["Faltan 3 días y vas en 38 %.", "En 2026 llevas 12 registros.", "Día 1 de 31", ""])
    func texto_loQueNoEsDinero_seQueda(texto: String) {
        #expect(AmountPrivacy.masked(in: texto) == texto)
    }

    /// Lo que escribe Yala IA llega con negritas: se tapan sin perder el formato ni cortar un emoji de antes.
    @Test func textoConFormato_conservaLaNegrita() throws {
        let original = AIInsightCardComponents.markdownAttributed("🍔 Comida: **S/ 11,821** este mes")
        let tapado = AmountPrivacy.masked(in: original)
        #expect(String(tapado.characters) == "🍔 Comida: S/ ••••• este mes")
        let rango = try #require(tapado.range(of: AmountPrivacy.mask))
        #expect(tapado[rango].inlinePresentationIntent == .stronglyEmphasized)
    }

    // MARK: - El cableado

    /// La raíz de cada ventana baja el ojo a todas las pantallas y a sus hojas, por dentro de `AppPreferences`.
    @Test func laRaiz_bajaElOjo() throws {
        let app = try Self.fuente("Yala/App/YalaApp.swift")
        let ojo = try #require(app.range(of: ".tapaMontosConElOjo()"))
        let preferencias = try #require(app.range(of: ".environment(bootstrapper.appPreferences)"))
        #expect(ojo.lowerBound < preferencias.lowerBound)
    }

    /// Un eje o una etiqueta con el formato corto no pasa por `AppPreferences`: cada vista lo tapa.
    @Test func losFormatosCortos_vanTapadosEnLasVistas() throws {
        let raiz = Self.repo.appendingPathComponent("Yala/App/Views")
        let ficheros = try #require(FileManager.default.enumerator(at: raiz, includingPropertiesForKeys: nil))
        var sueltos: [String] = []
        for case let url as URL in ficheros where url.pathExtension == "swift" {
            // Aquí se definen.
            if ["UIHelpers.swift", "YalaFormatterStatic.swift"].contains(url.lastPathComponent) { continue }
            for linea in try String(contentsOf: url, encoding: .utf8).components(separatedBy: "\n") {
                if linea.range(of: #"Text\(YalaFormatter(Static)?\.(axisK|compactCurrency|amountCompactTable|currency)\("#, options: .regularExpression) != nil {
                    sueltos.append("\(url.lastPathComponent): \(linea.trimmingCharacters(in: .whitespaces))")
                }
            }
        }
        #expect(sueltos.isEmpty, "Van con AmountPrivacy.text: \(sueltos)")
    }

    /// La imagen o el mensaje que recibe otra persona no puede salir con viñetas.
    @Test func loQueSeManda_noPasaPorElOjo() throws {
        #expect(try Self.fuente("Yala/App/Views/Groups/GroupShareableSummarySheet.swift").contains("appPreferences.currencySinTapar("))
        #expect(try Self.fuente("Yala/App/Views/Compartido/PrestamosHojas.swift").contains("paraMandar: true"))
        #expect(try Self.fuente("Yala/App/Views/DividirBoleta/DividirBoletaResultStep.swift").contains("money: moneyParaMandar"))
        // Las notificaciones y el aviso que se guarda en la Bandeja: taparlos ahí los dejaría con viñetas para siempre.
        let avisos = try Self.fuente("Yala/Services/Groups/GroupSettlementReminderService.swift")
        #expect(avisos.components(separatedBy: "PrestamosFichaDatos.dinero(").count == avisos.components(separatedBy: "paraMandar: true").count)
        #expect(try Self.fuente("Yala/App/Views/Planning/VentasEnCuotas24/VentaCuotasDetailView.swift").contains("monto: paraMandar("))
    }

    private static let repo = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private static func fuente(_ ruta: String) throws -> String {
        try String(contentsOf: repo.appendingPathComponent(ruta), encoding: .utf8)
    }
}
