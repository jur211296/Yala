//
//  IslaCompactaTests.swift
//  YalaTests
//
//  La píldora compacta de la isla (card YAL-665, decisión de Jürgen del 21-dic-2026). Con el logo y la mascota juntos a
//  la izquierda y la cifra a la derecha se recortaba («ala», media mascota y «20.00» apretado). Ahora, un elemento por
//  lado: el logo a la izquierda y, a la derecha, el reloj de la voz, «✓» o Yala IA; nunca la cifra. La mínima, el icono.
//
//  `YalaTests` no compila `YalaWidgets`: la red es leer el fichero, sin comentarios.
//

import Foundation
import Testing

struct IslaCompactaTests {

    private static let raiz = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    private static let tarjetas = raiz.appending(path: "YalaWidgets/LiveActivities24/LiveActivities24Tarjetas.swift")
    private static let tokens = raiz.appending(path: "YalaWidgets/Theme/WidgetDS.swift")

    /// Con ancho limitado (iPhone girado), Apple pide que cada lado de la compacta quepa en un círculo de 28 pt.
    private static let anchoLimitado: Double = 28

    /// El código sin comentarios de línea: un nombre citado en un comentario no cuenta.
    private static func codigo(_ url: URL) throws -> String {
        try String(contentsOf: url, encoding: .utf8)
            .split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }

    /// El tramo de `codigo` entre la primera aparición de `desde` y la siguiente de `hasta`.
    private static func tramo(_ codigo: String, desde: String, hasta: String) throws -> String {
        let inicio = try #require(codigo.range(of: desde), "No está «\(desde)».")
        let fin = try #require(codigo.range(of: hasta, range: inicio.upperBound..<codigo.endIndex),
                               "No está «\(hasta)» después de «\(desde)».")
        return String(codigo[inicio.upperBound..<fin.lowerBound])
    }

    /// El número de `static let <nombre>: CGFloat = <n>`.
    private static func constante(_ nombre: String, en codigo: String) throws -> Double {
        let patron = try Regex("static let \(nombre): CGFloat = ([0-9.]+)")
        let coincidencia = try #require(codigo.firstMatch(of: patron), "No está la constante \(nombre).")
        let texto = try #require(coincidencia.output[1].substring)
        return try #require(Double(texto))
    }

    private static func isla() throws -> String {
        let codigo = try codigo(tarjetas)
        let inicio = try #require(codigo.range(of: "enum TarjetaVivaIsla"))
        return String(codigo[inicio.lowerBound...])
    }

    @Test func laIzquierdaLlevaSoloElLogo() throws {
        let izquierda = try Self.tramo(Self.isla(), desde: "compactLeading:", hasta: "compactTrailing:")
        #expect(izquierda.contains("TarjetaVivaLogo("))
        #expect(!izquierda.contains("TarjetaVivaMascotaVista("), "La mascota volvió a la izquierda, junto al logo.")
        #expect(!izquierda.contains("HStack"), "Dos piezas a la izquierda no caben en el círculo de 28 pt.")
        #expect(!izquierda.contains("compacto"))
    }

    @Test func laDerechaNoLlevaLaCifra() throws {
        let isla = try Self.isla()
        let derecha = try Self.tramo(isla, desde: "compactTrailing:", hasta: "minimal:")
        #expect(derecha.contains("derecha(estado, mascota: mascota)"))
        #expect(!derecha.contains("compacto"))
        #expect(derecha.contains(".frame(maxWidth: ladoCompacto)"))

        let cuerpo = try Self.tramo(isla, desde: "static func derecha(", hasta: "static func derechaEntera(")
        #expect(!cuerpo.contains("compacto"), "La cifra volvió a la isla compacta.")
        // Lo que va, en su orden: el reloj de la voz manda, luego «✓», luego Yala IA.
        let reloj = try #require(cuerpo.range(of: "TarjetaVivaReloj("))
        let marca = try #require(cuerpo.range(of: "Text(verbatim: \"✓\")"))
        let mascota = try #require(cuerpo.range(of: "TarjetaVivaMascotaVista("))
        #expect(reloj.lowerBound < marca.lowerBound)
        #expect(marca.lowerBound < mascota.lowerBound)
        #expect(cuerpo.contains("hecho(estado)"))
        #expect(cuerpo.contains("TarjetaVivaMascotaVista.ladoIslaCompacta"))
        // Sin mascota, sin reloj y sin «hecho», la derecha queda vacía: ninguna rama `else` a secas que pinte algo.
        #expect(!cuerpo.contains("} else {"))
    }

    @Test func laMinimaLlevaSoloElIcono() throws {
        let minima = try Self.tramo(Self.isla(), desde: "minimal:", hasta: ".widgetURL(")
        #expect(minima.contains("TarjetaVivaIconoYala("))
        for ajeno in ["TarjetaVivaLogo(", "TarjetaVivaMascotaVista(", "compacto", "derecha("] {
            #expect(!minima.contains(ajeno), "La mínima pinta \(ajeno).")
        }
    }

    /// Cada lado cabe con poco ancho: la mascota de la compacta, el logo (su glifo mide 0,98 de su alto) y el tope de la
    /// derecha por debajo de los 52 pt del lado más estrecho.
    @Test func cadaLadoCabe() throws {
        let codigo = try Self.codigo(Self.tarjetas)
        let tokens = try Self.codigo(Self.tokens)
        #expect(try Self.constante("ladoIslaCompacta", en: codigo) <= Self.anchoLimitado)
        let altoLogo = try Self.constante("badgeSmall", en: tokens)
        let anchoGlifo = try Self.constante("anchoDelGlifo", en: codigo)
        #expect(altoLogo * anchoGlifo <= Self.anchoLimitado)
        #expect(try Self.constante("ladoCompacto", en: codigo) < 52)
        let izquierda = try Self.tramo(Self.isla(), desde: "compactLeading:", hasta: "compactTrailing:")
        #expect(izquierda.contains("TarjetaVivaLogo(alto: WidgetDS.Icon.badgeSmall)"))
    }
}
