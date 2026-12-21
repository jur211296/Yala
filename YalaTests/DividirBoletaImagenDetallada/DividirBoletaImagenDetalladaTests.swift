//
//  DividirBoletaImagenDetalladaTests.swift
//  YalaTests
//
//  La imagen A de «Dividir una boleta» (Jürgen, 21-dic-2026, tras la cena de 13): una tarjeta por persona con quien pagó
//  primero, un renglón por ítem con su fracción y su monto, la cantidad aparte del nombre, la propina con su regla, las
//  líneas no parejas dichas, el título de la salida y los montos a tamaño fijo. Con la cena de 13 se pintan además los
//  tres diseños (la evidencia del PR; `DIVIDIR_BOLETA_EVIDENCIA` dice dónde dejarlos).
//

import Foundation
import SwiftUI
import Testing
import UIKit

@testable import Yala

@Suite("Dividir una boleta · imagen con detalle (A)")
struct DividirBoletaImagenDetalladaTests {

    // MARK: - Fixture: la cena de 13 del 20-dic-2026

    static let texts = DividirBoletaImageBuilder.Texts(
        owedToOther: "A %@ le deben",
        oneOwesOther: "%1$@ le debe a %2$@",
        paidByTotal: "Pagó %1$@ · total %2$@",
        meName: "Jür",
        detailTitle: "Detalle de la boleta",
        payerBadge: "pagó · su parte",
        partOf: "%1$@ de %2$@",
        whole: "entero",
        fixedAmountOf: "monto fijo de %@",
        percent: "%@ %%",
        sharedAmong: "Entre %d",
        each: "%@ c/u",
        extraEqual: "por igual entre %d",
        extraProportional: "en proporción a lo consumido",
        footerTitle: "Dividido con Yala",
        footerSubtitle: "Reparte tu cuenta gratis",
        joinNames: { names in
            names.count < 2 ? names.joined() : names.dropLast().joined(separator: ", ") + " y " + (names.last ?? "")
        }
    )

    /// «S/ 1,188.00», con separador de miles como la app en Perú.
    static func money(_ cents: Int) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        return "S/ " + (formatter.string(from: NSNumber(value: Double(cents) / 100)) ?? "")
    }

    /// Lo contrario de `money`, para sumar lo que dice la imagen.
    static func cents(_ text: String) -> Int {
        let negative = text.hasPrefix("−")
        let digits = text.filter(\.isNumber)
        return (Int(digits) ?? 0) * (negative ? -1 : 1)
    }

    struct Cena {
        var people: [DividirBoletaPerson]
        var lines: [ReceiptSplitLine]
        func id(_ name: String) -> String { people.first { $0.name == name }?.id ?? "" }
        func ids(_ names: [String]) -> Set<String> { Set(names.map(id)) }
    }

    static let names = ["Caro", "Raqs", "Sofo", "Pi", "Gaby", "Lucho", "Sebas", "Davico", "Che", "Carlos", "Renata", "Diego"]

    static func cena(tip: ReceiptExtraShare = .equal) -> Cena {
        let me = DividirBoletaPerson(name: "Yo", isMe: true)
        var cena = Cena(people: [me] + names.map { DividirBoletaPerson(name: $0) }, lines: [])
        let pollo = ["Caro", "Raqs", "Sofo", "Pi", "Gaby", "Sebas", "Davico", "Che", "Carlos", "Renata", "Diego"]
        cena.lines = [
            ReceiptSplitLine(description: "12 Opción ilimitada de pollo", amount: 1188, kind: .item,
                             assignees: cena.ids(pollo).union([me.id])),
            ReceiptSplitLine(description: "4 Chicha milagrosa", amount: 220, kind: .item,
                             assignees: cena.ids(["Caro", "Raqs", "Gaby", "Diego"])),
            ReceiptSplitLine(description: "2 Chichas Milagrosas Extra Jür", amount: 110, kind: .item, assignees: [me.id]),
            ReceiptSplitLine(description: "1 Chicha Milagrosa Extra Davico", amount: 55, kind: .item,
                             assignees: cena.ids(["Davico"])),
            ReceiptSplitLine(description: "1 Chicha Milagrosa Extra Sebas", amount: 55, kind: .item,
                             assignees: cena.ids(["Sebas"])),
            ReceiptSplitLine(description: "2 Refill Chicha (chicas)", amount: 78, kind: .item,
                             assignees: cena.ids(["Caro", "Raqs", "Pi", "Gaby", "Renata"])),
            ReceiptSplitLine(description: "2 Brochetas de pollo", amount: 76, kind: .item, assignees: cena.ids(["Lucho"])),
            ReceiptSplitLine(description: "2 Agua", amount: 14, kind: .item, assignees: cena.ids(["Gaby", "Lucho"])),
            ReceiptSplitLine(description: "1 Pisco Sour", amount: 28, kind: .item, assignees: cena.ids(["Raqs"])),
            ReceiptSplitLine(description: "1 Apperol Spritz", amount: 29, kind: .item, assignees: cena.ids(["Diego"])),
            ReceiptSplitLine(description: "Propina", amount: 45, kind: .tip, extraShare: tip),
        ]
        return cena
    }

    static func image(_ cena: Cena, kind: DividirBoletaImageKind = .detailed, title: String? = "Cena del domingo")
        -> DividirBoletaImageContent? {
        DividirBoletaImageBuilder.make(
            kind: kind, merchant: title, dateText: "20 dic. 2026", lines: cena.lines, people: cena.people,
            mode: .byLines, payerID: cena.people[0].id, texts: texts, money: money)
    }

    /// La chicha de cuatro partida con reparto flexible.
    static func cenaConChicha(_ split: ReceiptLineSplit) -> Cena {
        var cena = cena()
        cena.lines[1].split = ReceiptLineSplit(
            mode: split.mode,
            values: Dictionary(uniqueKeysWithValues: split.values.map { (cena.id($0.key), $0.value) }))
        return cena
    }

    // MARK: - Tarjetas por persona

    @Test("Quien pagó va primero, con su marca y lo que consumió; después los demás en el orden de la boleta")
    func payerFirst() throws {
        let content = try #require(Self.image(Self.cena()))
        #expect(content.cards.count == 13)
        let first = try #require(content.cards.first)
        #expect(first.name == "Jür")
        #expect(first.isPayer)
        #expect(content.payerBadge == "pagó · su parte")
        #expect(content.cards.dropFirst().map(\.name) == Self.names)
        #expect(content.cards.dropFirst().allSatisfy { !$0.isPayer })
        #expect(first.items.map(\.text).contains("Chichas Milagrosas Extra Jür · entero"))
        #expect(content.detailTitle == "Detalle de la boleta")
    }

    @Test("Cada renglón dice la fracción y el total de la línea: «1/12 de S/ 1,188.00» y su monto")
    func fractionAndLineTotal() throws {
        let content = try #require(Self.image(Self.cena()))
        let raqs = try #require(content.cards.first { $0.name == "Raqs" })
        let pollo = try #require(raqs.items.first { $0.text.hasPrefix("Opción ilimitada de pollo") })
        #expect(pollo.text == "Opción ilimitada de pollo · 1/12 de S/ 1,188.00")
        #expect(pollo.amount == "S/ 99.00")
        let refill = try #require(raqs.items.first { $0.text.hasPrefix("Refill") })
        #expect(refill.text == "Refill Chicha (chicas) · 1/5 de S/ 78.00")
        #expect(refill.amount == "S/ 15.60")
        #expect(raqs.items.contains { $0.text == "Pisco Sour · entero" && $0.amount == "S/ 28.00" })
    }

    @Test("Se corrobora al céntimo: los renglones de cada tarjeta suman su monto y las tarjetas, el total")
    func everyCardAddsUp() throws {
        for tip in [ReceiptExtraShare.equal, .proportional] {
            let content = try #require(Self.image(Self.cena(tip: tip)))
            for card in content.cards {
                let items = card.items.map { Self.cents($0.amount) }.reduce(0, +)
                #expect(items == Self.cents(card.amount), "\(tip) · \(card.name)")
            }
            #expect(content.cards.map { Self.cents($0.amount) }.reduce(0, +) == 189_800)
            let payer = try #require(content.cards.first)
            #expect(Self.cents(content.headlineAmount) == 189_800 - Self.cents(payer.amount))
            #expect(content.subtitle == "Pagó Jür · total S/ 1,898.00")
        }
    }

    // MARK: - La cantidad, aparte del nombre

    @Test("La cantidad que la IA deja en el nombre va aparte: «Opción ilimitada de pollo × 12»")
    func quantityApart() throws {
        let content = try #require(Self.image(Self.cena()))
        let pollo = try #require(content.detailLines.first)
        #expect(pollo.name == "Opción ilimitada de pollo")
        #expect(pollo.quantity == "× 12")
        #expect(pollo.amount == "S/ 1,188.00")
        #expect(pollo.note == "Entre 12 · S/ 99.00 c/u")
        let pisco = try #require(content.detailLines.first { $0.name == "Pisco Sour" })
        #expect(pisco.quantity == nil, "Una cantidad de 1 no se enseña")
        #expect(pisco.note == "Raqs")
        // El dato guardado no cambia.
        #expect(Self.cena().lines[0].description == "12 Opción ilimitada de pollo")
    }

    @Test("Separar la cantidad: delante o detrás con marca; una medida se queda en el nombre")
    func splitQuantity() {
        typealias B = DividirBoletaImageBuilder
        #expect(B.splitQuantity("12 Opción ilimitada de pollo") == ("Opción ilimitada de pollo", 12))
        #expect(B.splitQuantity("2x Ceviche clásico") == ("Ceviche clásico", 2))
        #expect(B.splitQuantity("3 x Pisco sour") == ("Pisco sour", 3))
        #expect(B.splitQuantity("Gaseosa 500 ml ×2") == ("Gaseosa 500 ml", 2))
        #expect(B.splitQuantity("Agua x 3") == ("Agua", 3))
        #expect(B.splitQuantity("1 Pisco Sour") == ("Pisco Sour", nil))
        #expect(B.splitQuantity("1 L Chicha morada") == ("1 L Chicha morada", nil))
        #expect(B.splitQuantity("500 ml Inca Kola") == ("500 ml Inca Kola", nil))
        #expect(B.splitQuantity("2 xocolatl") == ("xocolatl", 2))
        #expect(B.splitQuantity("Lomo Max2") == ("Lomo Max2", nil))
        #expect(B.splitQuantity("Propina 10 %") == ("Propina 10 %", nil))
        #expect(B.splitQuantity("Mesa 12") == ("Mesa 12", nil))
    }

    // MARK: - Propina con su regla

    @Test("La propina dice su regla: «por igual entre 13» en cada tarjeta y en el detalle")
    func tipEqual() throws {
        let content = try #require(Self.image(Self.cena(tip: .equal)))
        for card in content.cards {
            let tip = try #require(card.items.last)
            #expect(tip.text == "Propina · por igual entre 13", "\(card.name)")
            #expect(["S/ 3.46", "S/ 3.47"].contains(tip.amount), "\(card.name): \(tip.amount)")
        }
        let line = try #require(content.detailLines.last)
        #expect(line.name == "Propina")
        // 45.00 entre 13 no es exacto: un «c/u» sería mentira.
        #expect(line.note == "Por igual entre 13")
        #expect(line.amount == "S/ 45.00")
    }

    @Test("En proporción: «en proporción a lo consumido»")
    func tipProportional() throws {
        let content = try #require(Self.image(Self.cena(tip: .proportional)))
        #expect(content.cards.allSatisfy { $0.items.last?.text == "Propina · en proporción a lo consumido" })
        #expect(content.detailLines.last?.note == "En proporción a lo consumido")
    }

    @Test("Un extra exacto a partes iguales sí dice cuánto a cada uno")
    func tipEqualExact() throws {
        var cena = Self.cena(tip: .equal)
        cena.lines[10].amount = 39
        let content = try #require(Self.image(cena))
        #expect(content.detailLines.last?.note == "Por igual entre 13 · S/ 3.00 c/u")
    }

    // MARK: - Líneas no parejas

    @Test("Una línea en %: la tarjeta dice «60 % de S/ 220.00» y el detalle el % de cada uno")
    func percentLine() throws {
        let cena = Self.cenaConChicha(ReceiptLineSplit(mode: .percent, values: [
            "Caro": 3000, "Raqs": 6000, "Gaby": 1000, "Diego": 0,
        ]))
        let content = try #require(Self.image(cena))
        let raqs = try #require(content.cards.first { $0.name == "Raqs" })
        let chicha = try #require(raqs.items.first { $0.text.hasPrefix("Chicha milagrosa") })
        #expect(chicha.text == "Chicha milagrosa · 60 % de S/ 220.00")
        #expect(chicha.amount == "S/ 132.00")
        // Quien quedó en 0 % no la paga: no sale en su tarjeta.
        let diego = try #require(content.cards.first { $0.name == "Diego" })
        #expect(!diego.items.contains { $0.text.hasPrefix("Chicha milagrosa") })
        let line = try #require(content.detailLines.first { $0.name == "Chicha milagrosa" })
        #expect(line.quantity == "× 4")
        #expect(line.note == "Caro 30 % · Raqs 60 % · Gaby 10 %")
        #expect(line.amount == "S/ 220.00")
    }

    @Test("Una línea por porciones: «2/5 de S/ 220.00» y «Raqs ×2» en el detalle")
    func portionsLine() throws {
        let cena = Self.cenaConChicha(ReceiptLineSplit(mode: .portions, values: [
            "Caro": 1, "Raqs": 2, "Gaby": 1, "Diego": 1,
        ]))
        let content = try #require(Self.image(cena))
        let raqs = try #require(content.cards.first { $0.name == "Raqs" })
        let chicha = try #require(raqs.items.first { $0.text.hasPrefix("Chicha milagrosa") })
        #expect(chicha.text == "Chicha milagrosa · 2/5 de S/ 220.00")
        #expect(chicha.amount == "S/ 88.00")
        let caro = try #require(content.cards.first { $0.name == "Caro" })
        #expect(caro.items.contains { $0.text == "Chicha milagrosa · 1/5 de S/ 220.00" && $0.amount == "S/ 44.00" })
        let line = try #require(content.detailLines.first { $0.name == "Chicha milagrosa" })
        #expect(line.note == "Caro ×1 · Raqs ×2 · Gaby ×1 · Diego ×1")
    }

    @Test("Una línea por monto: «monto fijo de S/ 220.00» y el monto de cada uno en el detalle")
    func amountLine() throws {
        let cena = Self.cenaConChicha(ReceiptLineSplit(mode: .amount, values: [
            "Caro": 10_000, "Raqs": 12_000, "Gaby": 0, "Diego": 0,
        ]))
        let content = try #require(Self.image(cena))
        let raqs = try #require(content.cards.first { $0.name == "Raqs" })
        #expect(raqs.items.contains { $0.text == "Chicha milagrosa · monto fijo de S/ 220.00" && $0.amount == "S/ 120.00" })
        let line = try #require(content.detailLines.first { $0.name == "Chicha milagrosa" })
        #expect(line.note == "Caro S/ 100.00 · Raqs S/ 120.00")
    }

    // MARK: - Título de la salida

    @Test("El título de la salida llega a la imagen; sin título, la imagen no dice «BOLETA»")
    func title() throws {
        #expect(Self.image(Self.cena(), title: "Cena del domingo · Pardos Chicken")?.title
            == "Cena del domingo · Pardos Chicken")
        #expect(Self.image(Self.cena(), title: "  Cena   del domingo ")?.title == "Cena del domingo")
        for empty in [nil, "", "   "] as [String?] {
            let content = try #require(Self.image(Self.cena(), title: empty))
            #expect(content.title == nil)
        }
        let summary = try #require(Self.image(Self.cena(), kind: .summary, title: "Cena del domingo"))
        #expect(summary.title == "Cena del domingo")
        #expect(summary.cards.isEmpty && summary.detailLines.isEmpty)
    }

    @MainActor
    @Test("Con el local leído, el título nace con él; a mano, vacío y se escribe")
    func titleFromRead() {
        let model = DividirBoletaModel(meName: "Yo", currencyCode: "PEN")
        model.addPerson(named: "Ana")
        model.apply(ReceiptSplitResponse(merchant: "  Pardos Chicken ", currency: "PEN", printedTotal: 20, lines: [
            .init(description: "1 Pollo", amount: 20, kind: "item", people: []),
        ]))
        #expect(model.outingTitle == "Pardos Chicken")
        model.outingTitle = "Cena del domingo"
        #expect(model.outingTitle == "Cena del domingo")

        let manual = DividirBoletaModel(meName: "Yo", currencyCode: "PEN")
        manual.addPerson(named: "Ana")
        manual.apply(ReceiptSplitResponse(merchant: "Pardos Chicken", currency: "PEN", printedTotal: 20, lines: [
            .init(description: "1 Pollo", amount: 20, kind: "item", people: []),
        ]))
        manual.useManualTotal(50)
        #expect(manual.outingTitle.isEmpty)
    }

    // MARK: - Montos a tamaño fijo y sin la rayita suelta

    static func cardSource() throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let source = try String(
            contentsOf: root.appending(path: "Yala/App/Views/DividirBoleta/DividirBoletaShareCard.swift"), encoding: .utf8)
        // Solo el código: lo que explican los comentarios no cuenta.
        return source.split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .map { line in line.range(of: " //").map { String(line[..<$0.lowerBound]) } ?? String(line) }
            .joined(separator: "\n")
    }

    @Test("Ningún monto de la imagen se encoge: todos por AmountLabel, fijo en los dos ejes")
    func amountsAtFixedSize() throws {
        let code = try Self.cardSource()
        #expect(!code.contains("minimumScaleFactor"), "Un monto que puede encogerse sale más chico que los demás")
        let amountLabel = try #require(code.range(of: "private struct AmountLabel"))
        let body = String(code[amountLabel.lowerBound...].prefix(900))
        #expect(body.contains(".fixedSize()"))
        #expect(body.contains(".lineLimit(1)"))
        #expect(!body.contains("fixedSize(horizontal: true, vertical: false)"))
        // Los montos de las filas, las tarjetas y el detalle pasan por él.
        for usage in ["text: row.amount", "text: card.amount", "text: item.amount", "text: line.amount"] {
            #expect(code.contains(usage), "\(usage)")
        }
    }

    @Test("El pie del diseño «Yala» no dibuja la rayita rosa suelta junto al logo")
    func noLoosePinkDash() throws {
        let code = try Self.cardSource()
        let brand = try #require(code.range(of: "private struct DividirBoletaBrandCard"))
        let receipt = try #require(code.range(of: "private struct DividirBoletaReceiptCard"))
        let brandCode = String(code[brand.lowerBound..<receipt.lowerBound])
        #expect(!brandCode.contains("DividirBoletaPalette.pink"))
    }

    // MARK: - Evidencia: la cena de 13 en los tres diseños

    @MainActor
    @Test("La cena de 13 se pinta en los tres diseños, «Con detalle» y con la chicha en %")
    func renderCena() throws {
        let folder = ProcessInfo.processInfo.environment["DIVIDIR_BOLETA_EVIDENCIA"]
            .map { URL(fileURLWithPath: $0) } ?? FileManager.default.temporaryDirectory
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let variants: [(String, Cena, DividirBoletaImageKind)] = [
            ("cena13", Self.cena(), .detailed),
            ("cena13-chicha-en-porcentaje", Self.cenaConChicha(ReceiptLineSplit(mode: .percent, values: [
                "Caro": 3000, "Raqs": 6000, "Gaby": 1000, "Diego": 0,
            ])), .detailed),
            ("cena13-resumen", Self.cena(), .summary),
        ]
        for (name, cena, kind) in variants {
            let content = try #require(Self.image(cena, kind: kind, title: "Cena del domingo · Pardos Chicken"))
            for style in DividirBoletaImageStyle.allCases {
                let renderer = ImageRenderer(content: DividirBoletaShareCard(content: content, style: style))
                renderer.scale = 2
                let image = try #require(renderer.uiImage)
                #expect(image.size.width == DividirBoletaShareCardMetrics.width)
                #expect(image.size.height >= DividirBoletaShareCardMetrics.minHeight)
                let data = try #require(image.pngData())
                try data.write(to: folder.appending(path: "despues-\(name)-\(style.rawValue).png"))
            }
        }
    }

    // MARK: - Contraste AA de los colores nuevos

    @Test("La tarjeta de quien pagó y su marca pasan AA (4,5:1) en los tres diseños")
    func contrastAA() {
        typealias P = DividirBoletaPalette
        let pairs: [(String, String, String)] = [
            ("Clara · tarjeta de quien pagó", P.lightInk, P.lightPayerCard),
            ("Clara · tarjeta de quien pagó, apoyo", P.lightInkSecondary, P.lightPayerCard),
            ("Clara · marca", P.lightAccentText, P.lightBadge),
            ("Yala · marca", P.brandBadgeText, P.turquoise),
            ("Boleta · marca", P.paperPinkText, P.paper),
        ]
        for (name, text, background) in pairs {
            let ratio = Self.contrast(text, background)
            #expect(ratio >= 4.5, "\(name): #\(text) sobre #\(background) da \(ratio)")
        }
    }

    private static func luminance(_ hex: String) -> Double {
        let value = Int(hex, radix: 16) ?? 0
        let channels = [(value >> 16) & 0xFF, (value >> 8) & 0xFF, value & 0xFF].map { Double($0) / 255 }
        let linear = channels.map { $0 <= 0.03928 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
    }

    private static func contrast(_ a: String, _ b: String) -> Double {
        let (la, lb) = (luminance(a), luminance(b))
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }
}
