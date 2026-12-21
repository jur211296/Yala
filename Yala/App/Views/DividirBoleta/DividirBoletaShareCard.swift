//
//  DividirBoletaShareCard.swift
//  Yala
//
//  La imagen de «Dividir una boleta» que se manda por WhatsApp, Instagram o el menú de compartir. No se navega a ella:
//  se rasteriza con `ImageRenderer`. Tres diseños con los colores y el logo de Yala (Jürgen, 26-nov-2026: «más de un
//  diseño, todos con colores y logo de Yala en algún lugar»):
//
//  - **Clara**: blanca, con la franja índigo de Yala arriba y el logo en blanco dentro.
//  - **Yala**: el índigo de la marca entero, las personas en tarjetas y el logo grande al pie.
//  - **Boleta**: papel de boleta, con el logo en índigo y el subrayado rosa del ícono.
//
//  «Con detalle» es la imagen A (Jürgen, 21-dic-2026, tras la cena de 13): una tarjeta por persona con quien pagó
//  primero, un renglón por ítem con su fracción o su parte y su monto, y «Detalle de la boleta» con cada línea una vez.
//
//  Las dos reglas de `GroupShareableSummaryCard` valen igual: **ni un `@Environment` aquí dentro** (el contenido se
//  hostea fuera del árbol de la app y uno sin resolver tumba la app) y **colores fijos** (`DividirBoletaPalette`, con su
//  contraste medido en `DividirBoletaImagenTests` y `DividirBoletaImagenDetalladaTests`): la imagen tiene que verse igual
//  en cualquier teléfono. Los textos llegan ya escritos y formateados (`DividirBoletaImageContent`). Tamaños de letra
//  fijos por lo mismo, y **ningún monto se encoge**: con 13 personas, el de las tarjetas largas salía al 60 % (Raqs,
//  Gaby, 20-dic-2026) porque se podía encoger y su alto no estaba fijo.
//

import SwiftUI

/// Ancho de la tarjeta en puntos; el alto mínimo sale de la proporción 4:5 (WhatsApp y el feed de Instagram).
enum DividirBoletaShareCardMetrics {
    static let width: CGFloat = 360
    static var minHeight: CGFloat { width * 5 / 4 }
}

struct DividirBoletaShareCard: View {
    let content: DividirBoletaImageContent
    let style: DividirBoletaImageStyle

    var body: some View {
        Group {
            switch style {
            case .light: DividirBoletaLightCard(content: content)
            case .brand: DividirBoletaBrandCard(content: content)
            case .receipt: DividirBoletaReceiptCard(content: content)
            }
        }
        .frame(width: DividirBoletaShareCardMetrics.width)
        .frame(minHeight: DividirBoletaShareCardMetrics.minHeight, alignment: .top)
    }
}

// MARK: - Piezas comunes

private func hex(_ value: String) -> Color { Color(hex: value) }

/// El logo «yala» (vectorial, blanco en el catálogo) teñido del color que pida el diseño.
private struct YalaWordmark: View {
    let color: Color
    let height: CGFloat

    var body: some View {
        Image("YalaLogo")
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(height: height)
            .foregroundStyle(color)
            .accessibilityHidden(true)
    }
}

/// El ícono de la app (índigo con la estrella turquesa y el subrayado rosa).
private struct YalaAppIcon: View {
    let size: CGFloat

    var body: some View {
        Image("YalaIconBranded")
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
            .accessibilityHidden(true)
    }
}

private struct InitialsBadge: View {
    let initials: String
    let colorHex: String
    var size: CGFloat = 30

    var body: some View {
        Text(initials)
            .font(.system(size: size * 0.4, weight: .bold)) // A11Y-DT: imagen rasterizada, tamaño fijo
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(Circle().fill(hex(colorHex)))
    }
}

/// Un monto: siempre a su tamaño, en una línea, sin encogerse ni ceder sitio. `.fixedSize()` en los DOS ejes: fijar solo
/// el ancho dejaba que el alto de una fila larga lo apretara, y con `minimumScaleFactor` salía más chico que los demás.
private struct AmountLabel: View {
    let text: String
    let size: CGFloat
    let color: Color
    var weight: Font.Weight = .bold
    var design: Font.Design = .rounded

    var body: some View {
        Text(text)
            .font(.system(size: size, weight: weight, design: design)) // A11Y-DT: imagen rasterizada
            .monospacedDigit()
            .foregroundStyle(color)
            .lineLimit(1)
            .fixedSize()
            .layoutPriority(1)
    }
}

/// Los colores y la letra de «Con detalle» en cada diseño.
private struct DetailInk {
    let ink: Color
    let inkSecondary: Color
    let rule: Color
    /// Fondo de cada tarjeta; `nil` = sin tarjetas, separadas por una regla (el papel de boleta).
    let cardFill: Color?
    let cardStroke: Color?
    let payerFill: Color?
    let payerStroke: Color?
    let badgeText: Color
    let badgeFill: Color
    let titleColor: Color
    let design: Font.Design
    let dashed: Bool

    var amountDesign: Font.Design { design == .monospaced ? .monospaced : .rounded }
}

/// La marca de quien pagó: «pagó · su parte».
private struct PayerBadge: View {
    let text: String
    let ink: DetailInk

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold, design: ink.design)) // A11Y-DT: imagen rasterizada
            .foregroundStyle(ink.badgeText)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(Capsule().fill(ink.badgeFill))
            .fixedSize()
    }
}

/// Una regla horizontal, continua o a trazos (la del papel de boleta).
private struct Rule: View {
    let color: Color
    let dashed: Bool

    var body: some View {
        if dashed {
            Line().stroke(color, style: StrokeStyle(lineWidth: 1, dash: [4, 4])).frame(height: 1)
        } else {
            Rectangle().fill(color).frame(height: 1)
        }
    }
}

/// La tarjeta de una persona: nombre, su parte y un renglón por ítem con su fracción y su monto.
private struct DetailPersonCard: View {
    let card: DividirBoletaImageContent.PersonCard
    let badge: String
    let ink: DetailInk

    private var boxed: Bool { ink.cardFill != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .center, spacing: 10) {
                InitialsBadge(initials: card.initials, colorHex: card.colorHex, size: 30)
                VStack(alignment: .leading, spacing: 3) {
                    Text(card.name)
                        .font(.system(size: 15.5, weight: .semibold, design: ink.design)) // A11Y-DT: imagen rasterizada
                        .foregroundStyle(ink.ink)
                    if card.isPayer {
                        PayerBadge(text: badge, ink: ink)
                    }
                }
                Spacer(minLength: 8)
                AmountLabel(text: card.amount, size: 17, color: ink.ink, design: ink.amountDesign)
            }
            ForEach(card.items) { item in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(item.text)
                        .font(.system(size: 12, design: ink.design)) // A11Y-DT: imagen rasterizada
                        .foregroundStyle(ink.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    AmountLabel(text: item.amount, size: 12, color: ink.ink, weight: .medium, design: ink.amountDesign)
                }
                .padding(.leading, 40)
            }
        }
        .padding(boxed ? 12 : 0)
        .padding(.vertical, boxed ? 0 : 4)
        .background {
            let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
            if card.isPayer, let fill = ink.payerFill {
                shape.fill(fill).overlay(shape.stroke(ink.payerStroke ?? .clear, lineWidth: 1.5))
            } else if let fill = ink.cardFill {
                shape.fill(fill).overlay(shape.stroke(ink.cardStroke ?? .clear, lineWidth: 1))
            }
        }
    }
}

/// «Detalle de la boleta»: cada línea una vez, con la cantidad aparte, cómo se partió y su total.
private struct DetailLinesBlock: View {
    let title: String
    let lines: [DividirBoletaImageContent.DetailLine]
    let ink: DetailInk

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 15, weight: .bold, design: ink.design)) // A11Y-DT: imagen rasterizada
                .foregroundStyle(ink.titleColor)
                .padding(.top, 4)
            Rule(color: ink.rule, dashed: ink.dashed)
            ForEach(lines) { line in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    VStack(alignment: .leading, spacing: 1) {
                        title(line)
                            .font(.system(size: 12.5, design: ink.design)) // A11Y-DT: imagen rasterizada
                            .fixedSize(horizontal: false, vertical: true)
                        if !line.note.isEmpty {
                            Text(line.note)
                                .font(.system(size: 11.5, design: ink.design)) // A11Y-DT: imagen rasterizada
                                .foregroundStyle(ink.inkSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    AmountLabel(text: line.amount, size: 12.5, color: ink.ink, weight: .semibold, design: ink.amountDesign)
                }
            }
        }
    }
}

extension DetailLinesBlock {
    /// «Opción ilimitada de pollo × 12» en un solo texto: si el nombre parte de renglón, la cantidad va detrás de él.
    fileprivate func title(_ line: DividirBoletaImageContent.DetailLine) -> Text {
        let name = Text(verbatim: line.name).fontWeight(.semibold).foregroundStyle(ink.ink)
        guard let quantity = line.quantity else { return name }
        // Espacios duros: «× 12» no se separa del nombre ni se parte.
        let glued = "\u{00A0}" + quantity.replacingOccurrences(of: " ", with: "\u{00A0}")
        let suffix = Text(verbatim: glued).fontWeight(.medium).foregroundStyle(ink.inkSecondary)
        return Text("\(name)\(suffix)")
    }
}

/// «Con detalle» entero: las tarjetas y el detalle de la boleta.
private struct DetailedBody: View {
    let content: DividirBoletaImageContent
    let ink: DetailInk
    let spacing: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            ForEach(content.cards) { card in
                DetailPersonCard(card: card, badge: content.payerBadge, ink: ink)
                if ink.cardFill == nil, card.id != content.cards.last?.id {
                    Rule(color: ink.rule, dashed: ink.dashed)
                }
            }
            if !content.detailLines.isEmpty {
                DetailLinesBlock(title: content.detailTitle, lines: content.detailLines, ink: ink)
                    .padding(.top, 6)
            }
        }
    }
}

// MARK: - Clara

private struct DividirBoletaLightCard: View {
    let content: DividirBoletaImageContent

    private let ink = hex(DividirBoletaPalette.lightInk)
    private let inkSecondary = hex(DividirBoletaPalette.lightInkSecondary)
    private let hairline = hex(DividirBoletaPalette.lightHairline)

    private var detailInk: DetailInk {
        DetailInk(
            ink: ink, inkSecondary: inkSecondary, rule: hairline,
            cardFill: hex(DividirBoletaPalette.lightBackground), cardStroke: hairline,
            payerFill: hex(DividirBoletaPalette.lightPayerCard), payerStroke: hex(DividirBoletaPalette.lightBadge),
            badgeText: hex(DividirBoletaPalette.lightAccentText), badgeFill: hex(DividirBoletaPalette.lightBadge),
            titleColor: ink, design: .default, dashed: false)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Group {
                if content.kind == .detailed {
                    DetailedBody(content: content, ink: detailInk, spacing: 10)
                } else {
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(content.rows) { row in
                            HStack(alignment: .center, spacing: 12) {
                                InitialsBadge(initials: row.initials, colorHex: row.colorHex)
                                Text(row.name)
                                    .font(.system(size: 16, weight: .semibold)) // A11Y-DT: imagen rasterizada
                                    .foregroundStyle(ink)
                                Spacer(minLength: 8)
                                AmountLabel(text: row.amount, size: 17, color: ink)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 20)
            Spacer(minLength: 0)
            footer
        }
        .background(hex(DividirBoletaPalette.lightBackground))
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center) {
                YalaWordmark(color: hex(DividirBoletaPalette.onIndigo), height: 44)
                Spacer()
                Text(content.dateText)
                    .font(.system(size: 12.5, weight: .medium)) // A11Y-DT: imagen rasterizada
                    .foregroundStyle(hex(DividirBoletaPalette.onIndigoSecondary))
            }
            if let title = content.title {
                Text(title)
                    .font(.system(size: 14, weight: .semibold)) // A11Y-DT: imagen rasterizada
                    .foregroundStyle(hex(DividirBoletaPalette.onIndigo))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6)
            }
            Text(content.headline)
                .font(.system(size: 15, weight: .medium)) // A11Y-DT: imagen rasterizada
                .foregroundStyle(hex(DividirBoletaPalette.onIndigo))
            AmountLabel(text: content.headlineAmount, size: 38, color: hex(DividirBoletaPalette.onIndigo))
            Text(content.subtitle)
                .font(.system(size: 12.5)) // A11Y-DT: imagen rasterizada
                .foregroundStyle(hex(DividirBoletaPalette.onIndigoSecondary))
        }
        .padding(.horizontal, 22)
        .padding(.top, 20)
        .padding(.bottom, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [hex(DividirBoletaPalette.indigoDeep), hex(DividirBoletaPalette.indigo)],
                startPoint: .topLeading, endPoint: .bottomTrailing)
        )
        .overlay(alignment: .bottomLeading) {
            // El subrayado rosa del ícono, bajo la franja.
            Rectangle().fill(hex(DividirBoletaPalette.pink)).frame(width: 56, height: 4)
                .padding(.leading, 22)
                .offset(y: 2)
        }
    }

    private var footer: some View {
        HStack(spacing: 10) {
            YalaAppIcon(size: 26)
            VStack(alignment: .leading, spacing: 1) {
                Text(content.footerTitle)
                    .font(.system(size: 13, weight: .semibold)) // A11Y-DT: imagen rasterizada
                    .foregroundStyle(ink)
                Text(content.footerSubtitle)
                    .font(.system(size: 12)) // A11Y-DT: imagen rasterizada
                    .foregroundStyle(inkSecondary)
            }
            Spacer()
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 14)
        .overlay(alignment: .top) { Rectangle().fill(hairline).frame(height: 1) }
    }
}

// MARK: - Yala

private struct DividirBoletaBrandCard: View {
    let content: DividirBoletaImageContent

    private let onBrand = hex(DividirBoletaPalette.onIndigo)
    private let onBrandSecondary = hex(DividirBoletaPalette.brandInkSecondary)

    private var detailInk: DetailInk {
        DetailInk(
            ink: onBrand, inkSecondary: onBrandSecondary, rule: onBrandSecondary.opacity(0.4),
            cardFill: hex(DividirBoletaPalette.brandCard), cardStroke: nil,
            payerFill: hex(DividirBoletaPalette.brandCard), payerStroke: hex(DividirBoletaPalette.turquoise),
            badgeText: hex(DividirBoletaPalette.brandBadgeText), badgeFill: hex(DividirBoletaPalette.turquoise),
            titleColor: onBrand, design: .default, dashed: false)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                if let title = content.title {
                    Text(title)
                        .font(.system(size: 13, weight: .semibold)) // A11Y-DT: imagen rasterizada
                        .foregroundStyle(onBrand)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Text(content.dateText)
                    .font(.system(size: 12.5, weight: .medium)) // A11Y-DT: imagen rasterizada
                    .foregroundStyle(onBrandSecondary)
                    .fixedSize()
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(content.headline)
                    .font(.system(size: 22, weight: .bold)) // A11Y-DT: imagen rasterizada
                    .foregroundStyle(onBrand)
                AmountLabel(text: content.headlineAmount, size: 40, color: onBrand)
                Text(content.subtitle)
                    .font(.system(size: 12.5)) // A11Y-DT: imagen rasterizada
                    .foregroundStyle(onBrandSecondary)
            }
            if content.kind == .detailed {
                DetailedBody(content: content, ink: detailInk, spacing: 8)
            } else {
                VStack(spacing: 8) {
                    ForEach(content.rows) { row in
                        HStack(alignment: .center, spacing: 12) {
                            InitialsBadge(initials: row.initials, colorHex: row.colorHex, size: 32)
                                .overlay(Circle().stroke(onBrand.opacity(0.9), lineWidth: 1.5))
                            Text(row.name)
                                .font(.system(size: 16, weight: .semibold)) // A11Y-DT: imagen rasterizada
                                .foregroundStyle(onBrand)
                            Spacer(minLength: 8)
                            AmountLabel(text: row.amount, size: 19, color: onBrand)
                        }
                        .padding(12)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous).fill(hex(DividirBoletaPalette.brandCard)))
                    }
                }
            }
            Spacer(minLength: 0)
            HStack(alignment: .bottom) {
                // El logo ya trae su subrayado rosa: el rectángulo que iba debajo quedaba suelto a la izquierda,
                // porque el dibujo del logo tiene margen transparente (20-dic-2026).
                YalaWordmark(color: onBrand, height: 60)
                Spacer()
                VStack(alignment: .trailing, spacing: 1) {
                    Text(content.footerTitle)
                        .font(.system(size: 13, weight: .semibold)) // A11Y-DT: imagen rasterizada
                        .foregroundStyle(onBrand)
                    Text(content.footerSubtitle)
                        .font(.system(size: 12)) // A11Y-DT: imagen rasterizada
                        .foregroundStyle(onBrandSecondary)
                }
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(
            ZStack(alignment: .topTrailing) {
                LinearGradient(
                    colors: [hex(DividirBoletaPalette.indigoDeep), hex(DividirBoletaPalette.indigo)],
                    startPoint: .top, endPoint: .bottom)
                Image(systemName: "sparkle")
                    .font(.system(size: 64, weight: .bold)) // A11Y-DT: imagen rasterizada, adorno
                    .foregroundStyle(hex(DividirBoletaPalette.turquoise).opacity(0.85))
                    .padding(.top, 54)
                    .padding(.trailing, 18)
                    .accessibilityHidden(true)
            }
        )
    }
}

// MARK: - Boleta

private struct DividirBoletaReceiptCard: View {
    let content: DividirBoletaImageContent

    private let ink = hex(DividirBoletaPalette.paperInk)
    private let inkSecondary = hex(DividirBoletaPalette.paperInkSecondary)
    private let rule = hex(DividirBoletaPalette.paperRule)
    private let accent = hex(DividirBoletaPalette.paperAccent)

    private var detailInk: DetailInk {
        DetailInk(
            ink: ink, inkSecondary: inkSecondary, rule: rule,
            cardFill: nil, cardStroke: nil, payerFill: nil, payerStroke: nil,
            badgeText: hex(DividirBoletaPalette.paperPinkText), badgeFill: .clear,
            titleColor: accent, design: .monospaced, dashed: true)
    }

    var body: some View {
        VStack(alignment: .center, spacing: 14) {
            VStack(spacing: 6) {
                YalaWordmark(color: accent, height: 54)
                Rectangle().fill(hex(DividirBoletaPalette.pink)).frame(width: 34, height: 4)
            }
            .padding(.top, 6)
            VStack(spacing: 2) {
                if let title = content.title {
                    Text(title)
                        .font(.system(size: 13, weight: .semibold, design: .monospaced)) // A11Y-DT: imagen rasterizada
                        .foregroundStyle(ink)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(content.dateText)
                    .font(.system(size: 12, design: .monospaced)) // A11Y-DT: imagen rasterizada
                    .foregroundStyle(inkSecondary)
            }
            dashedRule
            VStack(spacing: 2) {
                Text(content.headline)
                    .font(.system(size: 15, weight: .semibold)) // A11Y-DT: imagen rasterizada
                    .foregroundStyle(hex(DividirBoletaPalette.paperPinkText))
                AmountLabel(text: content.headlineAmount, size: 36, color: ink)
                Text(content.subtitle)
                    .font(.system(size: 12)) // A11Y-DT: imagen rasterizada
                    .foregroundStyle(inkSecondary)
            }
            dashedRule
            Group {
                if content.kind == .detailed {
                    DetailedBody(content: content, ink: detailInk, spacing: 8)
                } else {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(content.rows) { row in
                            HStack(alignment: .firstTextBaseline) {
                                Text(row.name)
                                    .font(.system(size: 15, weight: .semibold, design: .monospaced)) // A11Y-DT: imagen rasterizada
                                    .foregroundStyle(ink)
                                Spacer(minLength: 8)
                                AmountLabel(text: row.amount, size: 15, color: ink, design: .monospaced)
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Spacer(minLength: 0)
            dashedRule
            HStack(spacing: 8) {
                YalaAppIcon(size: 22)
                Text(content.footerTitle + " · " + content.footerSubtitle)
                    .font(.system(size: 12, weight: .medium)) // A11Y-DT: imagen rasterizada
                    .foregroundStyle(accent)
            }
            .padding(.bottom, 4)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 22)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(hex(DividirBoletaPalette.paper))
        .overlay(alignment: .top) { ReceiptEdge().fill(hex(DividirBoletaPalette.indigo)).frame(height: 8) }
        .overlay(alignment: .bottom) {
            ReceiptEdge().fill(hex(DividirBoletaPalette.indigo)).frame(height: 8).rotationEffect(.degrees(180))
        }
    }

    private var dashedRule: some View { Rule(color: rule, dashed: true) }
}

/// El borde dentado de una boleta, como franja índigo arriba y abajo.
private struct ReceiptEdge: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let tooth: CGFloat = 12
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        var x = rect.maxX
        var down = false
        while x > rect.minX {
            x -= tooth / 2
            path.addLine(to: CGPoint(x: max(x, rect.minX), y: down ? rect.maxY : rect.minY + rect.height / 2))
            down.toggle()
        }
        path.closeSubpath()
        return path
    }
}

private struct Line: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}
