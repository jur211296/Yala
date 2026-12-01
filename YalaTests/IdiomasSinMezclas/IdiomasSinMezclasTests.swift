//
//  IdiomasSinMezclasTests.swift
//  YalaTests
//
//  Barrido de idiomas del 1-dic-2026: fija las palabras de OTRA variante que se corrigieron, para que un texto
//  nuevo copiado de uno viejo no las vuelva a traer. Lee los catálogos FUENTE (app y widget) vía `#filePath`, así
//  cubre todos los `.strings` de cada carpeta y no solo `Localizable.strings`.
//
//  - pt-PT: sin portugués de Brasil (`você`, «registro», «Salvar», «seção», gerundio «estão chegando») y sin el trato
//    formal mezclado con el «tu» del resto («Toque», «Escolha», «o seu…»).
//  - en-GB: ortografía británica («Uncategorised», «favourite», «Personalisation», «cancelled»).
//  - en: ortografía de EE. UU. («Canceling», «Check» y no «Tick»).
//  - es-ES: sin «computadora», «celular» ni «boleta».
//  - es-419: sin «chichas», «tócale», «depa» ni «micro».
//
//  Fuera, a propósito: las palabras del buscador de categorías (`subcategory.words.*`, no se muestran) y las semillas
//  de depuración (`devseed.*`, `uitestDemo.*`).
//

import Foundation
import Testing

struct IdiomasSinMezclasTests {

    private static let repoRoot: URL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()  // IdiomasSinMezclas/
        .deletingLastPathComponent()  // YalaTests/
        .deletingLastPathComponent()  // raíz del repo

    /// Todos los textos de un idioma en la app y en el widget: «fichero:clave» → texto.
    private func texts(_ code: String) -> [String: String] {
        var out: [String: String] = [:]
        for base in ["Yala/Resources", "YalaWidgets/Resources"] {
            let dir = Self.repoRoot.appendingPathComponent(base).appendingPathComponent("\(code).lproj")
            let files: [URL]
            do {
                files = try FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
            } catch {
                Issue.record("No se pudo leer \(dir.path): \(error)")
                continue
            }
            for file in files where file.pathExtension == "strings" {
                guard let dict = NSDictionary(contentsOf: file) as? [String: String] else { continue }
                for (key, value) in dict {
                    if key.hasPrefix("subcategory.words.") || key.hasPrefix("devseed.") || key.hasPrefix("uitestDemo.") {
                        continue
                    }
                    out["\(base)/\(file.lastPathComponent):\(key)"] = value
                }
            }
        }
        return out
    }

    private func offenders(_ code: String, _ pattern: String, caseInsensitive: Bool = false) throws -> [String] {
        let regex = try NSRegularExpression(pattern: pattern, options: caseInsensitive ? [.caseInsensitive] : [])
        return texts(code).filter { _, text in
            regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil
        }.map { "\($0.key) = \($0.value)" }.sorted()
    }

    @Test func catalogsAreRead() {
        for code in ["pt-PT", "en-GB", "en", "es-ES", "es-419"] {
            #expect(texts(code).count > 1000, "\(code): no se leyeron los catálogos (¿ruta?)")
        }
    }

    @Test func europeanPortuguese_hasNoBrazilianWords() throws {
        let found = try offenders("pt-PT",
            #"\b[Vv]ocê\b|\b[Rr]egistr(o|os|ar|ado|ada|ados|adas)\b|\bSalvar\b|\bsalvas?\b|\bseção\b|\bestão chegando\b"#
            + #"|\bBuscar um\b|\bAssinaturas\b|\bConfirme sua\b|\bTe devem\b"#)
        #expect(found.isEmpty, "pt-PT con palabras de Brasil: \(found.prefix(8))")
    }

    @Test func europeanPortuguese_speaksWithTu() throws {
        let found = try offenders("pt-PT",
            #"\b(Toque|Escolha|Copie|Abra|Crie|Adicione|Confirme|Tente|Registe|Selecione|Pergunte|Divida|Escreva|Escreva)\b"#
            + #"|\b(O|A|Os|As|o|a|os|as) (seu|sua|seus|suas) (dia|nota|resumo|registos|orçamentos|favoritos|logótipo|fotografia|estilo|endereço|banco|e-mail)\b"#
            + #"|\bAo seu estilo\b"#)
        #expect(found.isEmpty, "pt-PT con trato formal mezclado con «tu»: \(found.prefix(8))")
    }

    @Test func britishEnglish_usesBritishSpelling() throws {
        let found = try offenders("en-GB",
            #"\b(Uncategorized|Personalization|Favorites?|Colorful|Organization|Organizing|Prioritize|Minimize|finalize|recognize|unrealized|customization|canceled|apartment)\b"#,
            caseInsensitive: true)
        #expect(found.isEmpty, "en-GB con ortografía de EE. UU.: \(found.prefix(8))")
    }

    @Test func americanEnglish_usesAmericanSpelling() throws {
        let found = try offenders("en", #"\bCancelling\b|\bTick “"#)
        #expect(found.isEmpty, "en con ortografía británica: \(found.prefix(8))")
    }

    @Test func spainSpanish_hasNoLatinAmericanWords() throws {
        let found = try offenders("es-ES", #"\b(computadora|celular|boleta)\b"#, caseInsensitive: true)
        #expect(found.isEmpty, "es-ES con palabras de Latinoamérica: \(found.prefix(8))")
    }

    @Test func neutralLatinAmericanSpanish_hasNoLocalWords() throws {
        let found = try offenders("es-419", #"\b(chichas|tócale|depa|micro)\b"#, caseInsensitive: true)
        #expect(found.isEmpty, "es-419 con palabras de un solo país: \(found.prefix(8))")
    }
}
