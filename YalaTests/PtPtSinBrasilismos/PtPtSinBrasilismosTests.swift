//
//  PtPtSinBrasilismosTests.swift
//  YalaTests
//
//  El portugués de Portugal de la app (pt-PT) sin palabras ni giros de Brasil (1-dic-2026).
//  Dos redes: (1) las palabras corregidas no vuelven en ninguna cadena de pt-PT, salvo en las claves que la app
//  empareja por texto o que leen las pruebas (`qa/l10n-review/claves-protegidas.txt` y `descartadas.txt`);
//  (2) las cadenas corregidas conservan la forma europea, para que un reemplazo masivo no las devuelva al Brasil.
//

import Foundation
import Testing

@Suite("pt-PT sin brasileñismos")
struct PtPtSinBrasilismosTests {

    /// Claves que no se corrigen a propósito: semillas DEBUG (las buscan las pruebas y las capturas), frases de Siri
    /// (tienen que casar con Atajos) y los textos por defecto de los avisos (la app los reconoce por su texto).
    private func protegida(_ key: String) -> Bool {
        key.hasPrefix("devseed.") || key.hasPrefix("uitestDemo.") || key.hasPrefix("shortcut.siri")
            || key == "notifications.lunchTime.text" || key == "notifications.endOfDay.text"
    }

    private var ptPT: [String: String] { StringsFileParser.parseStrings(forLocale: "pt-PT") }

    @Test("Las palabras de Brasil corregidas no reaparecen en pt-PT")
    func sinPalabrasDeBrasil() throws {
        let strings = ptPT
        #expect(!strings.isEmpty, "No se pudo leer el Localizable.strings de pt-PT")
        let patron = #"\b[Rr]egistr(ar|ad[oa]s?|e|ei)\b|\b[Pp]lanejad\w*|\bPorcentagem\b|\bRoupas & calçados\b|\breparos\b"#
            + #"|\bShows\b|\bgames\b|café da manhã|\bcachorro\b|Algo deu errado|\bcanadense\b|\bSua parte\b"#
            + #"|\bsua parte»|\bTuas finanças\b|\bTeu fluxo\b|\bAssinaturas\b|\bSomente\b|\bunderscores\b|\bIdioma do app\b"#
            + #"|\bo app\b|\bPeríodo padrão\b|\bFaixa\b|\bpara frente\b|\binclusive\b|\bTe emprestaram\b|\bBuscar\b"#
            + #"|^(Importando|Autenticando|Mostrando|Corrigindo) |\bContinuar aguardando\b|\bTags?\b|\bpor tag\b"#
        let regex = try NSRegularExpression(pattern: patron)
        let achados = strings.filter { key, text in
            !protegida(key) && regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil
        }.map { "\($0.key): \($0.value)" }.sorted()
        #expect(achados.isEmpty, "pt-PT con formas de Brasil: \(achados.prefix(8))")
    }

    @Test("Las subcategorías y etiquetas corregidas mantienen la forma de Portugal")
    func formasEuropeas() {
        let s = ptPT
        let esperadas: [String: String] = [
            "subcategory.clothing": "Roupa & calçado",
            "subcategory.maintenance": "Manutenção & reparações",
            "subcategory.shows": "Espetáculos & eventos",
            "subcategory.hobbies": "Hobbies & jogos",
            "subcategory.delivery": "Entregas ao domicílio",
            "subcategory.homeInsurance": "Seguro de habitação",
            "subcategory.gifts": "Prendas",
            "groups.splitLines.yourShareTitle": "A tua parte",
            "groups.splitLines.splitYourShare": "Dividir a tua parte",
            "tab.search": "Pesquisar",
            "shortcut.applePay.title": "Registar pagamento Apple Pay",
            "split.typePercentageShort": "Percentagem",
        ]
        for (key, valor) in esperadas {
            #expect(s[key] == valor, "\(key): «\(s[key] ?? "—")» en vez de «\(valor)»")
        }
    }

    @Test("El texto que cita otra cadena sigue citándola tras la corrección")
    func citasCoherentes() throws {
        let s = ptPT
        let dividir = try #require(s["groups.splitLines.splitYourShare"])
        #expect(s["bulkEdit.cannotEditSplitRecipeCategory"]?.contains("«\(dividir)»") == true)
        let buscar = try #require(s["tab.search"])
        #expect(s["pj22.language.inIOSFooter"]?.contains("«\(buscar)»") == true)
        let panorama = try #require(s["panel.panorama.title"])
        #expect(s["tutorials.createAccount.step1.desc"]?.contains(panorama) == true)
    }
}
