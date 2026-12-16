//
//  LoteL29VoseoTests.swift
//  YalaTests
//
//  Lote L29 · YAL-68: el español de Argentina va entero en voseo (BRAND-VOICE §9.4). Recorre TODAS las tablas de
//  `es-AR.lproj` (`.strings` y `.stringsdict`) buscando formas de tú que en voseo no existen. Solo formas inequívocas: el
//  futuro («verás»), «vas» o «estás» se escriben igual con vos, y un imperativo a principio de frase puede ser tercera
//  persona («Abre su detalle», en las ayudas de VoiceOver). Medido el 15-dic-2026: 230 casos en `origin/2.4`, 0 ahora.
//
//  Fuera, a propósito: las frases de Siri (`siriShortcuts.*`) y lo citado entre comillas. Siri entrena con el texto base
//  en español de `AppShortcuts.xcstrings`, que no tiene es-AR: la frase que la persona dice tiene que ser esa.
//

import Foundation
import Testing

struct LoteL29VoseoTests {

    private static let presentes = "tienes|puedes|quieres|eres|debes|necesitas|haces|vienes|prefieres|recuerdas|"
        + "entiendes|conoces|sueles|vuelves|encuentras|piensas|sabes|usas|eliges|escribes|creas|añades|cambias|borras|"
        + "conectas|compartes|pagas|gastas|ahorras|apuntas|importas|exportas"
    private static let pronombres = "tú|Tú|contigo|Contigo|ti"
    private static let encliticos = "Inténtalo|inténtalo|Revísalo|revísalo|Tócalo|tócalo|Elígelo|Hazlo|hazlo|Ponle|"
        + "ponle|Dime|dime|Escríbenos|escríbenos|Cámbialo|Actívalo|actívalo|Desactívalo|Añádelo|Guárdalo|Bórralo|"
        + "Ábrelo|Créalo|Elimínalo|Pruébalo|pruébalo|Compártelo|Asegúrate|asegúrate|Suscríbete|suscríbete|Inicia sesión"
    private static let imperativos = "Toca|Elige|Selecciona|Intenta|Desliza|Pulsa|Comprueba|Introduce|Ve a"

    private static let letra = "[\\p{L}\\p{N}_]"
    private static let patrones: [NSRegularExpression] = {
        let sueltas = [presentes, pronombres, encliticos].map { "(?<!\(letra))(\($0))(?!\(letra))" }
        let alEmpezar = "(?:^|[.!?:]\\s+|[¡¿]|\\n)(\(imperativos))(?!\(letra))"
        // Un patrón que no compila se queda fuera y lo caza `patronesCazanElTuteo` (espera 4).
        return (sueltas + [alEmpezar]).compactMap { patron in
            do {
                return try NSRegularExpression(pattern: patron)
            } catch {
                print("LoteL29VoseoTests: patrón inválido: \(error)")
                return nil
            }
        }
    }()

    private static var carpeta: URL {
        URL(fileURLWithPath: "\(#filePath)")
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Yala/Resources/es-AR.lproj")
    }

    private static func textos(_ valor: Any) -> [String] {
        switch valor {
        case let texto as String: return [texto]
        case let diccionario as [String: Any]: return diccionario.values.flatMap(textos)
        case let lista as [Any]: return lista.flatMap(textos)
        default: return []
        }
    }

    /// Los tuteos de un texto, sin lo citado entre comillas.
    static func tuteos(en texto: String) -> [String] {
        let sinCitas = texto.replacingOccurrences(of: "\"[^\"]*\"|“[^”]*”", with: "", options: .regularExpression)
        let rango = NSRange(sinCitas.startIndex..., in: sinCitas)
        return patrones.flatMap { patron in
            patron.matches(in: sinCitas, range: rango).compactMap { coincidencia in
                Range(coincidencia.range(at: 1), in: sinCitas).map { String(sinCitas[$0]) }
            }
        }
    }

    @Test("Los patrones compilan y cazan el tuteo que había")
    func patronesCazanElTuteo() {
        #expect(Self.patrones.count == 4)
        #expect(Self.tuteos(en: "Si quieres, inténtalo de nuevo.") == ["quieres", "inténtalo"])
        #expect(Self.tuteos(en: "Toca el botón para seguir.") == ["Toca"])
        #expect(Self.tuteos(en: "Tú") == ["Tú"])
        // Lo que en voseo se escribe igual, o es tercera persona, no cuenta.
        #expect(Self.tuteos(en: "Vas a ver tu saldo. Abre su detalle. Cuando quieras, verás acá tu nota.").isEmpty)
        #expect(Self.tuteos(en: "Si querés, intentalo de nuevo. Tocá el botón. Vos.").isEmpty)
        #expect(Self.tuteos(en: "Decí: \"Anota un gasto en Yala\".").isEmpty)
    }

    @Test("Ninguna tabla de es-AR tutea")
    func ningunTuteoEnArgentina() throws {
        let ficheros = try FileManager.default.contentsOfDirectory(at: Self.carpeta, includingPropertiesForKeys: nil)
            .filter { ["strings", "stringsdict"].contains($0.pathExtension) }
        #expect(ficheros.count > 50)
        var encontrados: [String] = []
        for fichero in ficheros {
            let datos = try Data(contentsOf: fichero)
            let tabla = try #require(
                try PropertyListSerialization.propertyList(from: datos, format: nil) as? [String: Any],
                "\(fichero.lastPathComponent) no se lee"
            )
            for (clave, valor) in tabla where !clave.hasPrefix("siriShortcuts.") {
                for texto in Self.textos(valor) {
                    for forma in Self.tuteos(en: texto) {
                        encontrados.append("\(fichero.lastPathComponent) · \(clave) · «\(forma)»")
                    }
                }
            }
        }
        #expect(encontrados.isEmpty, "Tuteo en es-AR:\n\(encontrados.sorted().joined(separator: "\n"))")
    }
}
