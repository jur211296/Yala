//
//  HistoricoAnonimoComerciosTests.swift
//  YalaTests
//
//  Lote «Web y textos de 2.3.1» (2026-12-07), card «Política de privacidad: histórico de comercios anónimo». Su criterio:
//  la política lo describe en todos los idiomas y el histórico no guarda montos ni identidad.
//
//  Lo que ya fijaba «Comercios en común» (2.3) y aquí NO se repite: que cada aporte de la cola codifica dos claves
//  (`ComerciosEnComunAporteTests`) y que el lote semanal de «Tambo» sale como `{TAMBO, supermarket}`
//  (`ComerciosEnComunSyncTests`). Lo nuevo:
//
//  1. El texto crudo de un banco o de Apple Pay trae importe, tarjeta y fecha DENTRO del nombre. Nada de eso llega ni al
//     fichero local que espera el envío ni al lote que sale por el transporte.
//  2. La forma del aporte es `merchant` + `kind` y nada más: un campo nuevo en `ComercioAporte` pone esto en rojo.
//  3. Cada uno de los 16 idiomas de la app abre una política web (`AppConstants.privacyURL`) que describe el histórico.
//

import Foundation
import Testing

@testable import Yala

@MainActor
@Suite("Web y textos 2.3.1 — el histórico de comercios es anónimo", .serialized)
struct HistoricoAnonimoComerciosTests {

    /// Un aviso de banco con todo lo que NO debe viajar: importe, últimos dígitos de tarjeta, fecha y sucursal.
    private static let crudo = "IZI*TAMBO+ S/ 25.90 TARJ 4557 1234 06/12/2026 AV LARCO 1153 LIMA"
    private static let prohibidos = ["25", "90", "4557", "1234", "2026", "06/12", "LARCO", "1153", "S/"]

    @Test func loQueEsperaEnElTelefono_noGuardaImporteTarjetaNiFecha() throws {
        let carpeta = FileManager.default.temporaryDirectory
            .appendingPathComponent("historico-anonimo-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: carpeta, withIntermediateDirectories: true)
        defer {
            do {
                try FileManager.default.removeItem(at: carpeta)
            } catch {
                #if DEBUG
                print("HistoricoAnonimoTests: Error: \(error)")
                #endif
            }
        }
        let archivo = carpeta.appendingPathComponent("comercios-en-comun.json")

        let e = try ComerciosEscenario.make()
        let comunes = ComerciosEnComun(archivo: archivo)
        comunes.transporte = e.transporte
        comunes.registrarAporte(merchantRaw: Self.crudo, subcategory: e.super_, source: .applePay, visibles: e.visibles)

        // Control: el aporte entró, así que el fichero tiene algo que mirar.
        #expect(comunes.estado.cola == [ComercioAporte(merchant: "TAMBO", kind: "supermarket")])
        // Solo los TEXTOS del fichero: las fechas del estado (cuándo entró la cola) van como número y no son del gasto.
        let textos = Self.textos(en: try JSONSerialization.jsonObject(with: Data(contentsOf: archivo)))
        #expect(textos.contains("TAMBO"))
        for texto in textos {
            for prohibido in Self.prohibidos {
                #expect(!texto.contains(prohibido), "El fichero local guarda «\(texto)»")
            }
        }
    }

    private static func textos(en valor: Any) -> [String] {
        switch valor {
        case let texto as String: return [texto]
        case let lista as [Any]: return lista.flatMap { textos(en: $0) }
        case let mapa as [String: Any]: return mapa.flatMap { [$0.key] + textos(en: $0.value) }
        default: return []
        }
    }

    @Test func elLoteQueSale_soloLlevaComercioYTipo() async throws {
        var e = try ComerciosEscenario.make()
        var ahora = e.ahora
        e.comunes.now = { ahora }
        e.comunes.mostrarAviso = { _ in }
        e.comunes.registrarAporte(merchantRaw: Self.crudo, subcategory: e.super_, source: .applePay, visibles: e.visibles)
        e.comunes.registrarAporte(merchantRaw: "BOTICA SAN JOSE 2 SUC 14 S/ 12.40", subcategory: e.farmacia,
                                  source: .emailAlert, visibles: e.visibles)
        await e.comunes.sincronizarSiToca()
        ahora = ahora.addingTimeInterval(ComerciosEnComun.semana)
        await e.comunes.sincronizarSiToca()
        e.ahora = ahora

        let lote = try #require(e.transporte.lotes.first)
        #expect(Set(lote) == [ComercioAporte(merchant: "TAMBO", kind: "supermarket"),
                              ComercioAporte(merchant: "BOTICA SAN JOSE", kind: "pharmacy")])
        for aporte in lote {
            let llevaCifras = aporte.merchant.contains { $0.isNumber }
            #expect(!llevaCifras, "Viajan cifras: «\(aporte.merchant)»")
        }
    }

    @Test func elAporteTieneDosCampos_niUnoMas() {
        let campos = Mirror(reflecting: ComercioAporte(merchant: "TAMBO", kind: "supermarket")).children.compactMap(\.label)
        #expect(campos == ["merchant", "kind"],
                "Un campo nuevo en lo que sale del teléfono cambia la política de privacidad: \(campos)")
    }

    // MARK: - La política que abre cada idioma de la app

    private static let repoRoot = URL(fileURLWithPath: "\(#filePath)")
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private static let idiomasDeLaApp = ["de", "en-GB", "en", "es-419", "es-AR", "es-ES", "es", "fr", "it", "ja", "nl",
                                         "pl", "pt-BR", "pt-PT", "pt", "zh-Hans"]

    /// El bloque de `translations.ts` de cada idioma de la web, por su clave («es», «pt-pt», «zh-Hans»…).
    private static func bloquesDeLaWeb() throws -> [String: String] {
        let url = repoRoot.appendingPathComponent("Web/src/i18n/translations.ts")
        let lineas = try String(contentsOf: url, encoding: .utf8).components(separatedBy: "\n")
        var bloques: [String: String] = [:]
        var actual: String?
        for linea in lineas {
            // Un idioma abre a dos espacios: `  es: {` o `  'pt-pt': {`.
            if linea.hasPrefix("  "), !linea.hasPrefix("   "), linea.hasSuffix(": {") {
                actual = String(linea.dropFirst(2).dropLast(3)).replacingOccurrences(of: "'", with: "")
                continue
            }
            if let actual { bloques[actual, default: ""] += linea + "\n" }
        }
        return bloques
    }

    @Test func cadaIdiomaDeLaApp_abreUnaPoliticaQueDescribeElHistorico() throws {
        let bloques = try Self.bloquesDeLaWeb()
        #expect(bloques.count >= 11, "No se leyeron los idiomas de la web: \(bloques.keys.sorted())")
        for idioma in Self.idiomasDeLaApp {
            let ruta = AppConstants.webLocalePath(forLocalization: idioma)
            let clave = ruta.isEmpty ? "es" : String(ruta.dropLast())
            let bloque = try #require(bloques[clave], "\(idioma) abre /\(ruta)privacy y la web no tiene ese idioma")
            let linea = try #require(
                bloque.components(separatedBy: "\n").first { $0.contains("privacyCommonMerchantsText:") },
                "La política en «\(clave)» (la que abre \(idioma)) no describe el histórico de comercios"
            )
            #expect(linea.count > 400, "«\(clave)»: el texto del histórico está vacío o recortado")
            #expect(linea.contains("90"), "«\(clave)»: el texto del histórico no dice cuándo se borra")
        }
    }

    @Test func laPaginaDePrivacidad_pintaElTextoDelHistorico() throws {
        let url = Self.repoRoot.appendingPathComponent("Web/src/components/PrivacyPage.astro")
        let pagina = try String(contentsOf: url, encoding: .utf8)
        // Va como párrafo dentro de la sección de la IA, con su nombre en negrita al principio del propio texto.
        #expect(pagina.contains("md(t.privacyCommonMerchantsText)"))
    }
}
