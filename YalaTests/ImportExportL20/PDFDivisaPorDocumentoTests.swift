//
//  PDFDivisaPorDocumentoTests.swift
//  YalaTests
//
//  Lote L20, card YAL-85: las páginas de un estado de cuenta en PDF que no escriben la divisa heredan la de la página que
//  sí la escribe, también en la hoja de la foto de siempre, que lee cada página por separado. Antes esas páginas salían
//  sin cuenta. Dos PDF de una misma tanda no se mezclan, y una foto suelta no hereda nada.
//

import Foundation
import SwiftData
import Testing
import UIKit

@testable import Yala

@Suite("PDF L20 · La divisa se hereda dentro de cada PDF de la tanda", .serialized)
@MainActor
struct PDFDivisaPorDocumentoTests {

    private func pagina(_ monedas: [String?]) -> VisionResponse {
        VisionResponse(
            imageType: "list",
            transactions: monedas.enumerated().map { indice, moneda in
                VisionTransaction(amount: -Double(indice + 1), date: "2026-11-30", merchant: "PRUEBA \(indice)",
                                  note: nil, currency: moneda)
            },
            confidence: VisionConfidence(overall: 0.9, imageType: 0.9))
    }

    @Test("Cada PDF hereda su moneda; dos PDF con monedas distintas no se mezclan y una foto suelta no hereda")
    func inheritsPerDocument() {
        let tanda: [(document: Int?, response: VisionResponse)] = [
            (0, pagina(["PEN"])),
            (0, pagina([nil, nil])),
            (1, pagina(["USD"])),
            (nil, pagina([nil])),
            (1, pagina([nil])),
        ]
        let resultado = PDFPageImport.inheritingCurrencyPerDocument(tanda)
        #expect(resultado.map { $0.transactions.map(\.currency) } == [["PEN"], ["PEN", "PEN"], ["USD"], [nil], ["USD"]])
        // Control: leída como un solo documento, la tanda tiene dos monedas y no hereda nada.
        #expect(PDFPageImport.documentCurrency(tanda.map(\.response)) == nil)
    }

    @Test("La tanda numera los PDF: cada página sabe de qué documento es; una foto no es de ninguno")
    func batch_tracksTheDocumentOfEachPage() throws {
        var batch = ImageFileBatch(files: [.pdf(Self.pdf(pages: 2)), .image(Self.png()), .pdf(Self.pdf(pages: 1))])
        #expect(batch.advance() == .finished)
        #expect(batch.images.count == 4)
        let documentos = batch.images.map { batch.pageDocuments[ObjectIdentifier($0)] }
        #expect(documentos == [0, 0, nil, 1])
    }

    @Test("Con la moneda heredada, las páginas sin «S/» casan con la cuenta en soles")
    func inheritedPages_pickTheAccount() throws {
        let context = try makeTestContext()
        let soles = Account(name: "PRUEBA Soles", currencyCode: "PEN", colorHex: "#6366F1", iconName: "creditcard",
                            type: "General")
        let dolares = Account(name: "PRUEBA Dólares", currencyCode: "USD", colorHex: "#6366F1",
                              iconName: "creditcard", type: "General")
        context.insert(soles)
        context.insert(dolares)
        try context.save()

        let paginas = PDFPageImport.inheritingCurrencyPerDocument([(0, pagina(["PEN"])), (0, pagina([nil, nil]))])
        let borradores = paginas.flatMap {
            VisionDraftFactory.makeDraftsWithAccountChoice(from: $0, rawText: nil, context: context).map(\.draft)
        }
        #expect(borradores.count == 3)
        #expect(borradores.allSatisfy { $0.account === soles })
    }

    @Test("La hoja de la foto agrupa las páginas por PDF y crea los borradores con la moneda heredada")
    func imageSheet_usesThePerDocumentInheritance() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let view = try String(
            contentsOf: root.appendingPathComponent("Yala/App/Views/Image/ImageSelectionView.swift"), encoding: .utf8)
            .split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
        #expect(view.contains("pageDocuments: batch.pageDocuments"))
        #expect(view.contains("PDFPageImport.inheritingCurrencyPerDocument("))
        let read = try #require(view.range(of: "private func read(_ batch: [UIImage], appending: Bool)"))
        let body = view[read.upperBound...].prefix(6_000)
        let inherit = try #require(body.range(of: "inheritingCurrencyPerDocument"))
        let insert = try #require(body.range(of: "insert(readDrafts"))
        #expect(inherit.lowerBound < insert.lowerBound, "La herencia va antes de guardar los borradores.")
    }

    // MARK: - Ficheros de prueba

    private static func pdf(pages: Int) -> Data {
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 200, height: 200))
        return renderer.pdfData { context in
            for index in 0..<pages {
                context.beginPage()
                ("PRUEBA página \(index + 1)" as NSString).draw(at: CGPoint(x: 20, y: 20), withAttributes: nil)
            }
        }
    }

    private static func png() -> Data {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 40, height: 40))
        return renderer.pngData { context in
            UIColor.systemTeal.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 40, height: 40))
        }
    }
}
