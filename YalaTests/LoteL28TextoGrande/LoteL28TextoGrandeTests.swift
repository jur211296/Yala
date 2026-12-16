//
//  LoteL28TextoGrandeTests.swift
//  YalaTests
//
//  Lote L28 «Texto grande y VoiceOver» (15-dic-2026): dónde queda la tarjeta de la guía, cuánto encoge un importe y que
//  ninguna etiqueta de VoiceOver tape la cifra que hay debajo. Lo que se ve en pantalla lo fija `LoteL28TextoGrandeUITests`.
//

import CoreGraphics
import Foundation
import Testing

@testable import Yala

@Suite("L28 · la tarjeta de la guía no se sale de la pantalla")
struct LoteL28GuiaTests {

    /// Un iPhone SE con barra de navegación y de pestañas.
    private let techo: CGFloat = 64
    private let suelo: CGFloat = 584

    private func centro(_ foco: CGRect, arriba: Bool, alto: CGFloat, pegada: Bool = false) -> CGFloat {
        CoachMarkTooltipLogic.centerY(target: foco, isAbove: arriba, tooltipHeight: alto, safeTop: techo, safeBottom: suelo,
                                      hugsTarget: pegada, fixedGap: 80, hugGap: 20, screenMargin: 12)
    }

    @Test("Con sitio de sobra, la distancia de siempre")
    func conSitio_distanciaFija() {
        #expect(centro(CGRect(x: 0, y: 100, width: 300, height: 40), arriba: false, alto: 160) == 220)
        #expect(centro(CGRect(x: 0, y: 500, width: 300, height: 40), arriba: true, alto: 160) == 420)
    }

    @Test("Con un foco pegado al borde, la tarjeta entera se queda dentro", arguments: [true, false])
    func focoEnElBorde_tarjetaDentro(pegada: Bool) {
        let abajo = centro(CGRect(x: 0, y: 40, width: 300, height: 560), arriba: false, alto: 300, pegada: pegada)
        #expect(abajo + 150 <= suelo - 12)
        let arriba = centro(CGRect(x: 0, y: 60, width: 300, height: 500), arriba: true, alto: 300, pegada: pegada)
        #expect(arriba - 150 >= techo + 12)
    }

    @Test("Con texto grande, la tarjeta queda al lado del foco y no encima")
    func textoGrande_noTapaElFoco() {
        let foco = CGRect(x: 0, y: 80, width: 300, height: 60)
        let y = centro(foco, arriba: false, alto: 300, pegada: true)
        #expect(y - 150 >= foco.maxY)
        #expect(y + 150 <= suelo - 12)
    }

    @Test("Si no cabe entera, centrada entre las barras")
    func noCabe_centrada() {
        #expect(centro(CGRect(x: 0, y: 500, width: 300, height: 40), arriba: true, alto: 640) == (techo + suelo) / 2)
    }

    @Test("Antes de medir la tarjeta, la distancia fija")
    func sinMedir_distanciaFija() {
        #expect(centro(CGRect(x: 0, y: 500, width: 300, height: 40), arriba: true, alto: 0, pegada: true) == 420)
    }
}

@MainActor
@Suite("L28 · un importe encoge antes que cortarse")
struct LoteL28ImporteTests {

    @Test("A tamaño normal, lo de siempre; con texto de accesibilidad, mucho más")
    func escalaMinima() {
        #expect(AmountText.minimumScale(isAccessibilitySize: false) == 0.7)
        #expect(AmountText.minimumScale(isAccessibilitySize: true) <= 0.35)
    }
}

@Suite("L28 · VoiceOver lee la cifra de cada control con importe")
struct LoteL28VoiceOverTests {

    private static let raiz = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// Las líneas donde una etiqueta FIJA (`L10n.Algo.nombre`, sin argumentos) cubre un bloque con `AmountText` y la
    /// cadena de modificadores no pone `accessibilityValue`. `AmountText` se etiqueta solo con su cifra, pero la etiqueta
    /// del contenedor la sustituye: se oye el nombre y no cuánto.
    static func etiquetasQueTapanUnImporte(_ fuente: String) -> [Int] {
        let lineas = fuente.components(separatedBy: "\n")
        func sangria(_ l: String) -> Int { l.prefix { $0 == " " }.count }
        func texto(_ l: String) -> String { l.trimmingCharacters(in: .whitespaces) }
        func esModificador(_ l: String) -> Bool { texto(l).hasPrefix(".") || texto(l).hasPrefix("//") }

        var malas: [Int] = []
        for (i, linea) in lineas.enumerated()
        where texto(linea).range(of: #"^\.accessibilityLabel\(L10n(\.\w+)+\)$"#, options: .regularExpression) != nil {
            var fin = i
            while fin + 1 < lineas.count, esModificador(lineas[fin + 1]) { fin += 1 }
            // Hacia arriba: los modificadores de la misma cadena (también los de varias líneas) hasta el cierre del bloque.
            let nivel = sangria(linea)
            var cierre = i - 1
            while cierre > 0, !(texto(lineas[cierre]).hasPrefix("}") && [nivel, nivel - 4].contains(sangria(lineas[cierre]))) {
                // Otra vista al mismo nivel: la etiqueta es de ella (un `Image`, un `TextField`), no de un bloque.
                if sangria(lineas[cierre]) < nivel, !texto(lineas[cierre]).isEmpty { break }
                cierre -= 1
            }
            guard texto(lineas[cierre]).hasPrefix("}") else { continue }
            let borde = sangria(lineas[cierre])
            var apertura = cierre - 1
            while apertura > 0,
                  texto(lineas[apertura]).isEmpty || sangria(lineas[apertura]) > borde || texto(lineas[apertura]).hasPrefix("}") {
                apertura -= 1
            }
            let bloque = lineas[apertura...cierre].joined(separator: "\n")
            let cadena = lineas[cierre...fin].joined(separator: "\n")
            if bloque.contains("AmountText("), !cadena.contains(".accessibilityValue(") { malas.append(i + 1) }
        }
        return malas
    }

    @Test("El detector ve el caso malo y deja pasar el bueno")
    func detector() {
        let malo = """
            Button {
                abre()
            } label: {
                AmountText(value: 1, currencyCode: "PEN")
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.Algo.nombre)
            .accessibilityIdentifier("x")
            """
        #expect(Self.etiquetasQueTapanUnImporte(malo) == [7])
        let bueno = malo.replacingOccurrences(of: ".accessibilityIdentifier", with: ".accessibilityValue(cifra)\n.accessibilityIdentifier")
        #expect(Self.etiquetasQueTapanUnImporte(bueno).isEmpty)
        let ajeno = """
            VStack {
                AmountText(value: 1, currencyCode: "PEN")
                Image(systemName: "xmark")
                    .accessibilityLabel(L10n.Algo.cerrar)
            }
            """
        #expect(Self.etiquetasQueTapanUnImporte(ajeno).isEmpty)
    }

    @Test("Ninguna vista de la app tapa un importe con una etiqueta fija")
    func ningunaVista() throws {
        let carpeta = Self.raiz.appendingPathComponent("Yala/App")
        let ficheros = try #require(FileManager.default.enumerator(at: carpeta, includingPropertiesForKeys: nil))
        var malas: [String] = []
        var conImporte = 0
        for case let url as URL in ficheros where url.pathExtension == "swift" {
            let fuente = try String(contentsOf: url, encoding: .utf8)
            guard fuente.contains("AmountText(") else { continue }
            conImporte += 1
            malas += Self.etiquetasQueTapanUnImporte(fuente).map { "\(url.lastPathComponent):\($0)" }
        }
        #expect(conImporte > 50, "El barrido no leyó la app.")
        #expect(malas.isEmpty, "VoiceOver lee el nombre y no la cifra. Añade `.accessibilityValue` con el importe: \(malas)")
    }

    /// El registro descartado del chat pinta el importe con `Text`, fuera del detector: la fila se lee entera.
    @Test("La fila descartada del chat no se etiqueta solo «Descartado»")
    func filaDescartada() throws {
        let fuente = try String(
            contentsOf: Self.raiz.appendingPathComponent("Yala/App/Views/Chat/ChatTransactionDraftCard.swift"), encoding: .utf8)
        #expect(!fuente.contains(".accessibilityLabel(L10n.Chat.Draft.discardedBadge)"))
        let fila = try #require(fuente.range(of: "private var discardedRow"))
        #expect(fuente[fila.lowerBound...].prefix(600).contains(".accessibilityElement(children: .combine)"))
    }
}
