//
//  PDFPageCeilingTests.swift
//  YalaTests / Finde23GruposYMonitoreo
//
//  Lote 4 de 2.3 · ticket `pdf-pages-render-without-a-pixel-ceiling`: «Un PDF con páginas enormes se pinta sin techo de
//  píxeles». `PDFPageImport.render` pintaba cada página al doble de su mediaBox, sin tope.
//
//  Se mide y se fija:
//   1. qué mediaBox da un PDF hecho de una foto de 48 MP (`PDFPage(image:)`, lo que hace iOS al convertir una foto): el
//      tamaño de la foto en puntos, 8064 × 6048;
//   2. pintada, esa página no pasa del lado mayor con que entra una foto (con los dos extremos de la pasarela, 2048 y
//      4096), y conserva la proporción;
//   3. una página normal (A4) se sigue pintando a 2×, como antes;
//   4. la cuenta pura del tamaño, incluidos los bordes (vacía, no finita).
//

import PDFKit
import Testing
import UIKit

@testable import Yala

@Suite("Lote 4 · las páginas de un PDF se pintan con techo de píxeles", .serialized)
@MainActor
struct PDFPageCeilingTests {

    /// Una foto de 48 MP (8064 × 6048 px, escala 1) de un solo color: el contenido no importa, el tamaño sí.
    private func photo48MP() -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: 8064, height: 6048), format: format).image { context in
            UIColor.gray.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 8064, height: 6048))
        }
    }

    private func pixels(_ image: UIImage) -> CGSize {
        if let cg = image.cgImage { return CGSize(width: cg.width, height: cg.height) }
        return CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
    }

    /// Un PDF de verdad, con una página del tamaño pedido en puntos.
    private func pdfData(pageSize: CGSize) -> Data {
        UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: pageSize)).pdfData { context in
            context.beginPage()
            UIColor.black.setFill()
            context.fill(CGRect(x: 10, y: 10, width: 100, height: 20))
        }
    }

    // MARK: - (1) La medida: el mediaBox de un PDF hecho de una foto de 48 MP

    @Test func aPDFMadeFromA48MPPhoto_hasAMediaBoxOfThePhotoInPoints() throws {
        let page = try #require(PDFPage(image: photo48MP()))
        let box = page.bounds(for: .mediaBox).size
        #expect(box == CGSize(width: 8064, height: 6048), "mediaBox medido: \(box)")
        // Sin techo era 2× eso: 16128 × 12096 px, ~780 MB por página en memoria (4 bytes por píxel).
        #expect(Int(box.width * 2) * Int(box.height * 2) * 4 > 780_000_000)
    }

    // MARK: - (2) Pintada, no pasa del techo, en los dos extremos de la pasarela

    @Test(arguments: [2048, 4096])
    func the48MPPage_isRenderedWithinTheCeiling(maxEdge: Int) throws {
        let page = try #require(PDFPage(image: photo48MP()))
        let image = PDFPageImport.render(page, maxEdge: maxEdge)
        let size = pixels(image)
        #expect(max(size.width, size.height) <= CGFloat(maxEdge), "pintada a \(size) con techo \(maxEdge)")
        // Y no se queda corta: el lado mayor llega al techo (±2 px de redondeo del pintado).
        #expect(max(size.width, size.height) >= CGFloat(maxEdge - 2), "pintada a \(size) con techo \(maxEdge)")
        // Conserva la proporción 4:3.
        #expect(abs(size.width / size.height - 8064.0 / 6048.0) < 0.01)
    }

    @Test func theCeilingIsThePhotoIntakeEdge_byDefault() throws {
        let page = try #require(PDFPage(image: photo48MP()))
        let image = PDFPageImport.render(page)
        #expect(max(pixels(image).width, pixels(image).height) <= CGFloat(PhotoIntake.currentIntakeMaxEdge()))
    }

    /// El camino entero de un fichero elegido: `open` usa el mismo `render`.
    @Test func openingTheWholePDF_respectsTheCeiling() throws {
        guard case .pages(let pages, let total) = PDFPageImport.open(
            pdfData(pageSize: CGSize(width: 8064, height: 6048)), password: nil, room: 10) else {
            Issue.record("el PDF de prueba no se abrió"); return
        }
        #expect(total == 1)
        let size = pixels(try #require(pages.first))
        #expect(max(size.width, size.height) <= CGFloat(PhotoIntake.currentIntakeMaxEdge()))
    }

    // MARK: - (3) Una página normal sigue a 2×

    @Test func anA4Page_isStillRenderedAtTwiceItsSize() throws {
        let document = try #require(PDFDocument(data: pdfData(pageSize: CGSize(width: 595, height: 842))))
        let page = try #require(document.page(at: 0))
        let size = pixels(PDFPageImport.render(page, maxEdge: 2048))
        #expect(abs(size.width - 1190) <= 2 && abs(size.height - 1684) <= 2, "A4 pintada a \(size)")
    }

    // MARK: - (4) La cuenta pura

    @Test func renderPixelSize_table() {
        #expect(PDFPageImport.renderPixelSize(mediaBox: CGSize(width: 595, height: 842), maxEdge: 2048)
                == CGSize(width: 1190, height: 1684))
        #expect(PDFPageImport.renderPixelSize(mediaBox: CGSize(width: 8064, height: 6048), maxEdge: 4096)
                == CGSize(width: 4096, height: 3072))
        #expect(PDFPageImport.renderPixelSize(mediaBox: CGSize(width: 6048, height: 8064), maxEdge: 2048)
                == CGSize(width: 1536, height: 2048))
        #expect(PDFPageImport.renderPixelSize(mediaBox: .zero, maxEdge: 2048) == .zero)
        #expect(PDFPageImport.renderPixelSize(mediaBox: CGSize(width: CGFloat.infinity, height: 10), maxEdge: 2048) == .zero)
    }
}
