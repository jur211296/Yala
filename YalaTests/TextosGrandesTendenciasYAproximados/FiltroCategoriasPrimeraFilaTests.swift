//
//  FiltroCategoriasPrimeraFilaTests.swift
//  YalaTests
//
//  «Categoría ▾» de Registros (encargo del 29-nov-2026): al elegir una categoría, la hoja bajaba hasta el final para
//  enseñar sus subcategorías y la fila de arriba quedaba medio tapada por la barra de la hoja; para elegir otra de esa
//  fila había que subir un poco. Ahora baja lo justo para que el grupo quepa entero y se para en el borde de una fila.
//

import CoreGraphics
import Foundation
import Testing

@testable import Yala

@Suite("Filtro de categorías: la fila de arriba entera")
struct FiltroCategoriasPrimeraFilaTests {
    private typealias Logic = RecordsQuickCategoryDetentLogic

    /// Cinco filas de 90 con 8 de aire (como la rejilla de 3 columnas a tamaño normal) y el grupo debajo.
    private let rows: [CGFloat] = [16, 114, 212, 310, 408]
    private let groupTop: CGFloat = 560
    private let groupBottom: CGFloat = 690

    @Test func siTodoCabe_noBaja() {
        #expect(Logic.revealTop(rowTops: rows, groupTop: groupTop, groupBottom: groupBottom, viewport: 900, margin: 8) == 0)
    }

    @Test func siNoCabe_paraEnElBordeDeUnaFila_yElGrupoQuedaEntero() {
        let viewport: CGFloat = 480
        let top = Logic.revealTop(rowTops: rows, groupTop: groupTop, groupBottom: groupBottom, viewport: viewport, margin: 8)
        // En el borde de una fila: justo encima de una, con su aire.
        #expect(rows.contains(top + 8), "\(top) no es el borde de una fila")
        // El grupo, entero a la vista.
        #expect(top + viewport >= groupBottom + 8)
        // Y es la primera fila que lo permite: una fila antes, el grupo no cabría.
        if let previous = rows.last(where: { $0 - 8 < top }) {
            #expect(previous - 8 + viewport < groupBottom + 8)
        }
    }

    /// Con lo de antes («hasta el final») la fila de arriba quedaba cortada; con esto, nunca.
    @Test(arguments: stride(from: CGFloat(300), through: 700, by: 17).map { $0 })
    func conCualquierAlto_laFilaDeArribaNoQuedaCortada(_ viewport: CGFloat) {
        let top = Logic.revealTop(rowTops: rows, groupTop: groupTop, groupBottom: groupBottom, viewport: viewport, margin: 8)
        let rowHeight: CGFloat = 90
        for row in rows {
            let cut = row < top + 8 && row + rowHeight > top + 8
            #expect(!cut, "alto \(viewport): la fila de \(row) queda cortada con el borde en \(top)")
        }
    }

    @Test func siNingunaFilaDejaElGrupoEntero_elGrupoVaArriba() {
        let top = Logic.revealTop(rowTops: rows, groupTop: groupTop, groupBottom: groupBottom + 400, viewport: 300, margin: 8)
        #expect(top == groupTop - 8)
    }

    @Test func elAireDeAbajo_esSoloElQueFaltaParaLlegarAlBorde() {
        #expect(Logic.extraBottomRoom(revealTop: 300, contentHeight: 700, viewport: 480, slack: 24) == 104)
        #expect(Logic.extraBottomRoom(revealTop: 100, contentHeight: 700, viewport: 480, slack: 24) == 24)
        // Sin bajar, sin aire.
        #expect(Logic.extraBottomRoom(revealTop: 0, contentHeight: 300, viewport: 480, slack: 24) == 0)
    }

    @Test func lasFilasSalenDelBordeMasAltoDeSusTarjetas() {
        let tops: [Int: CGFloat] = [0: 20, 1: 16, 2: 18, 3: 114, 4: 120, 6: 212]
        #expect(Logic.rowTops(tileTops: tops, columns: 3) == [16, 114, 212])
        #expect(Logic.rowTops(tileTops: tops, columns: 0).isEmpty)
    }

    /// La hoja usa la regla y vacía el aire al no quedar nada elegido.
    @Test func laHoja_usaLaRegla() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let sheet = try String(
            contentsOf: root.appendingPathComponent("Yala/App/Views/Records/QuickFilters/RecordsQuickCategorySheet.swift"),
            encoding: .utf8)
        #expect(sheet.contains("RecordsQuickCategoryDetentLogic.revealTop("))
        #expect(sheet.contains("RecordsQuickCategoryDetentLogic.extraBottomRoom("))
        #expect(sheet.contains(".padding(.bottom, extraBottomRoom)"))
        #expect(sheet.contains("if newExpanded.isEmpty { extraBottomRoom = 0 }"))
        #expect(!sheet.contains("scrollTo(edge: .bottom)"), "volvió el «hasta el final»")
    }
}
