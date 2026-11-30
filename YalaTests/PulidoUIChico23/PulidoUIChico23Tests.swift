//
//  PulidoUIChico23Tests.swift
//  YalaTests
//
//  Pulido chico de 2.3 (encargo del 29-nov-2026):
//  1. «Compartido» en la fila desplegada de la lista de varios borradores de Voz y Foto, con el flujo de quien presenta.
//  2. Los textos de «Grupo» que quedaron sin uso, fuera de los 16 idiomas y del código.
//  4. «Ver menos −» del Sankey a la izquierda, lejos del botón flotante de Yala IA.
//  5. La foto de Grupos con la media altura de «Esto leí».
//  3. El chip de la cuenta baja a su propia línea, entero, cuando «Hoy · Cuenta · #» no cabe (el iPhone SE).
//

import Foundation
import SwiftUI
import Testing
@testable import Yala

private enum Fuente {
    static let raiz: URL = URL(fileURLWithPath: "\(#filePath)")
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// El código sin las líneas de comentario.
    static func codigo(_ ruta: String) throws -> String {
        try String(contentsOf: raiz.appending(path: ruta), encoding: .utf8)
            .components(separatedBy: "\n")
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }

    /// Todos los `.swift` de una carpeta, con su ruta.
    static func swifts(en carpeta: String) -> [URL] {
        let base = raiz.appending(path: carpeta)
        guard let e = FileManager.default.enumerator(at: base, includingPropertiesForKeys: nil) else { return [] }
        return e.compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
    }
}

@Suite("Pulido 2.3 · Compartido en la lista de varios (cableado)")
struct PulidoCompartidoListaTests {

    @Test func laFilaDesplegada_llevaElBotonArribaDeLaDescripcion() throws {
        let card = try Fuente.codigo("Yala/App/Views/Voice/VoiceDraftReviewCard.swift")
        let row = try #require(card.range(of: "private var rowLayout: some View"))
        let cardLayout = try #require(card.range(of: "private var cardLayout: some View"))
        let cuerpo = String(card[row.upperBound..<cardLayout.lowerBound])
        let boton = try #require(cuerpo.range(of: "if showsShareButton { shareChip }"))
        let descripcion = try #require(cuerpo.range(of: "descriptionLine"))
        #expect(boton.lowerBound < descripcion.lowerBound, "«Compartido» va arriba de la descripción, como en «Ver todo».")
    }

    @Test func laLista_lePasaElCompartidoALaTarjetaDeLaFila() throws {
        let lista = try Fuente.codigo("Yala/App/Views/Voice/MultiDraftReviewList.swift")
        #expect(lista.contains("var onShare: ((InboxDraft, SplitGroup) -> Void)? = nil"))
        #expect(lista.contains("onShare: onShare.map { share in { group in share(draft, group) } }"),
                "Cada fila convierte SU borrador.")
        #expect(lista.contains("style: .row, onShare: onShare"), "La tarjeta de la fila no recibe el compartido.")
    }

    /// Los dos anfitriones convierten lo de la lista con el MISMO flujo que la tarjeta de un solo borrador.
    @Test(arguments: [
        "Yala/App/Views/Image/ImageSelectionView.swift",
        "Yala/App/Views/Voice/VoiceRecordingView.swift",
    ])
    func elAnfitrion_conviertePorSuFlujo(_ ruta: String) throws {
        let fuente = try Fuente.codigo(ruta)
        let lista = try #require(fuente.range(of: "MultiDraftReviewList(drafts: drafts, selection: $selection"))
        let resto = String(fuente[lista.lowerBound...].prefix(400))
        #expect(resto.contains("onShare:"), "La lista no recibe «Compartido» en \(ruta).")
        #expect(resto.contains("conversionRequest = "), "«Compartido» de la lista no va al flujo de conversión.")
        #expect(fuente.contains(".draftGroupConversionFlow($conversionRequest"))
    }
}

@Suite("Pulido 2.3 · chip de la cuenta entero (cableado)")
struct PulidoChipCuentaTests {

    @Test func laFilaDeChips_pruebaUnaLineaYSiNoCabeBajaLaCuenta() throws {
        let card = try Fuente.codigo("Yala/App/Views/Voice/VoiceDraftReviewCard.swift")
        let row = try #require(card.range(of: "private var bottomRow: some View"))
        let next = try #require(card.range(of: "private var dateChip: some View"))
        let cuerpo = String(card[row.upperBound..<next.lowerBound])
        let fits = try #require(cuerpo.range(of: "ViewThatFits(in: .horizontal)"))
        let oneLine = try #require(cuerpo.range(of: "HStack(spacing: DS.Spacing.sm) {\n                    dateChip\n                    accountChip\n                    tagsChip"))
        let fallback = try #require(cuerpo.range(of: "VStack(spacing: DS.Spacing.sm)", range: oneLine.upperBound..<cuerpo.endIndex))
        #expect(fits.lowerBound < oneLine.lowerBound && oneLine.lowerBound < fallback.lowerBound,
                "Primero la línea entera; si no cabe, la cuenta en la suya.")
        // En la línea entera, nada encoge: si encogiera, «Cuenta Princi…» volvería a caber cortada.
        let lineaEntera = String(cuerpo[oneLine.lowerBound..<fallback.lowerBound])
        #expect(!lineaEntera.contains("shrinksInChipRow"))
    }
}

@Suite("Pulido 2.3 · textos de «Grupo» sin uso")
struct PulidoTextosGrupoSinUsoTests {

    static let locales = [
        "de", "en-GB", "en", "es-419", "es-AR", "es-ES", "es", "fr", "it", "ja", "nl", "pl", "pt-BR", "pt-PT", "pt",
        "zh-Hans",
    ]

    static let claves = ["panel.fabGroup", "inbox.convertToShared", "groups.d13.fab.noGroupsTitle"]

    @Test(arguments: locales)
    func ningunIdioma_tieneLasClavesNiLaTabla(_ locale: String) throws {
        let carpeta = Fuente.raiz.appending(path: "Yala/Resources/\(locale).lproj")
        let textos = try String(contentsOf: carpeta.appending(path: "Localizable.strings"), encoding: .utf8)
        for clave in Self.claves {
            #expect(!textos.contains("\"\(clave)\""), "Sigue \(clave) en \(locale).")
        }
        #expect(!FileManager.default.fileExists(atPath: carpeta.appending(path: "BandejaChipGrupo.strings").path),
                "Sigue la tabla del chip de grupo en \(locale).")
    }

    @Test func elCodigo_yaNoLasNombra() {
        let prohibidas = Self.claves + ["L10n.BandejaChipGrupo", "bandejaChipGrupo.", "noGroupsTitle"]
        var encontradas: [String] = []
        for url in Fuente.swifts(en: "Yala") {
            guard let texto = try? String(contentsOf: url, encoding: .utf8) else { continue }
            let codigo = texto.components(separatedBy: "\n")
                .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
                .joined(separator: "\n")
            for p in prohibidas where codigo.contains(p) { encontradas.append("\(url.lastPathComponent): \(p)") }
        }
        #expect(encontradas.isEmpty, "Vuelven textos retirados: \(encontradas)")
    }
}

@Suite("Pulido 2.3 · «Ver menos» del Sankey")
struct PulidoSankeyVerMenosTests {

    @Test func elBoton_vaALaIzquierda_lejosDelBotonDeYalaIA() {
        #expect(SankeySubcategoryExpansion.toggleAlignment == .leading)
    }

    @Test func laGrafica_usaEsaAlineacion() throws {
        let fuente = try Fuente.codigo("Yala/App/Views/Statistics/Sankey/SankeyChartView.swift")
        #expect(fuente.contains("subcategoryToggle\n                    .frame(maxWidth: .infinity, alignment: SankeySubcategoryExpansion.toggleAlignment)"))
        #expect(!fuente.contains("subcategoryToggle\n                    .frame(maxWidth: .infinity, alignment: .trailing)"))
    }
}

@Suite("Pulido 2.3 · foto de Grupos con la altura de «Esto leí»")
struct PulidoFotoGruposAlturaTests {

    @Test func losDetents_ofrecenLaMediaAlturaDeEstoLei() {
        let detents = ImageEntrySheetHeightLogic.detents(
            showsSeveralToReview: false, dynamicTypeSize: .large, partial: ImageEntrySheetHeightLogic.estoLeiPartial)
        #expect(detents == [ImageEntrySheetHeightLogic.estoLeiPartial, .large])
    }

    @Test func enElSE_laMediaAltura_alcanzaParaNotaYGuardar() {
        // iPhone SE: hoja máxima ~620 pt; la `.medium` del sistema (56 %) se queda en ~347, por debajo de lo que mide el
        // contenido. La de «Esto leí» sube a lo que mide.
        let alto = ImageEntrySheetHeightLogic.estoLeiPartialHeight(
            maxHeight: 620, systemMedium: 620 * ImageEntrySheetHeightLogic.systemMediumFraction, dynamicTypeSize: .large)
        #expect(alto == ImageEntrySheetHeightLogic.estoLeiContentHeight(dynamicTypeSize: .large))
        #expect(alto > 620 * ImageEntrySheetHeightLogic.systemMediumFraction)
    }

    @Test func laVista_pideEsaMediaAltura() throws {
        let fuente = try Fuente.codigo("Yala/App/Views/Groups/Captura/GroupPhotoCaptureView.swift")
        #expect(fuente.contains("@State private var selectedDetent: PresentationDetent = ImageEntrySheetHeightLogic.estoLeiPartial"))
        #expect(fuente.contains("partial: ImageEntrySheetHeightLogic.estoLeiPartial)"))
    }
}
