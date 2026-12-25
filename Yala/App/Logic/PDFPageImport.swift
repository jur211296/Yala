//
//  PDFPageImport.swift
//  Yala
//
//  Un PDF se lee página a página (ticket pdf-statement-reads-only-the-first-page, decisión 1B de Jürgen del 2026-10-07):
//  cada página es una foto más del registro por imagen, hasta 10 por vez, y cada una gasta un uso de foto en la pasarela
//  (que cuenta por llamada a `photo.read`). Si el PDF tiene contraseña, se pide en la hoja y se desbloquea aquí, en el
//  dispositivo: la contraseña no se guarda ni viaja, solo sube la imagen de cada página. Un estado de cuenta con texto
//  digital sube ese texto en vez de la imagen (`digitalTexts`, YAL-707): solo lo pide `EstadoDeCuentaLector`.
//

import PDFKit
import UIKit

enum PDFPageImport {
    /// Cuántas páginas (o fotos) se leen como mucho en una tanda. Lo decidió Jürgen el 2026-10-07 (opción 1B); también es
    /// el tope de fotos de siempre, y queda bajo la ráfaga de Pro en la pasarela (15 por minuto).
    static let maxPagesPerBatch = 10

    /// Lo que sale de abrir un PDF.
    enum OpenResult {
        /// Las páginas que caben, ya pintadas, y cuántas tiene el documento.
        case pages([UIImage], totalPages: Int)
        /// Tiene contraseña de apertura y no se dio ninguna.
        case needsPassword
        /// La contraseña dada no lo abre.
        case wrongPassword
        /// No es un PDF, está dañado o no tiene páginas.
        case unreadable
    }

    /// Cuántas páginas se pintan de un documento de `pageCount` cuando en la tanda quedan `room` huecos.
    static func pagesToRender(pageCount: Int, room: Int) -> Int {
        max(0, min(pageCount, room))
    }

    /// Abre el PDF y pinta sus primeras páginas, hasta `room`. Sin hueco no pide contraseña: no se leería nada.
    static func open(_ data: Data, password: String?, room: Int) -> OpenResult {
        guard let document = PDFDocument(data: data) else { return .unreadable }
        if room <= 0 {
            return .pages([], totalPages: document.pageCount)
        }
        if document.isLocked {
            guard let password, !password.isEmpty else { return .needsPassword }
            guard document.unlock(withPassword: password) else { return .wrongPassword }
        }
        let total = document.pageCount
        guard total > 0 else { return .unreadable }
        let count = pagesToRender(pageCount: total, room: room)
        var pages: [UIImage] = []
        for index in 0..<count {
            guard let page = document.page(at: index) else { continue }
            pages.append(render(page))
        }
        guard !pages.isEmpty else { return .unreadable }
        return .pages(pages, totalPages: total)
    }

    /// ¿Se puede abrir como PDF? Bloqueado cuenta como sí: la contraseña se pide después, en la hoja. Lo usa el soltar en el
    /// iPad para no guardar en `PendingImages/` lo que nunca se va a poder leer.
    nonisolated static func canOpen(_ data: Data) -> Bool {
        guard let document = PDFDocument(data: data) else { return false }
        return document.isLocked || document.pageCount > 0
    }

    /// Techo de una página pintada (ticket `pdf-pages-render-without-a-pixel-ceiling`, lote 4 de 2.3): el lado mayor con
    /// que entra una foto para leerla (`PhotoIntake.currentIntakeMaxEdge()`, de 2048 a 4096 px). Un PDF hecho de una foto de
    /// 48 MP trae un mediaBox de 8064 × 6048 puntos (medido con `PDFPage(image:)`, `PDFPageCeilingTests`), y a 2× eran
    /// 16128 × 12096 píxeles: unos 780 MB por página, y hasta diez por tanda. Con el techo, como mucho 64 MB por página, y
    /// lo que se pinta de más se tiraba igual: la foto se reduce después a ese mismo lado mayor.
    nonisolated static func renderPixelSize(mediaBox: CGSize, maxEdge: Int) -> CGSize {
        let longest = max(mediaBox.width, mediaBox.height)
        guard longest.isFinite, longest > 0, maxEdge > 0 else { return .zero }
        let scale = min(2, CGFloat(maxEdge) / longest)
        return CGSize(width: (mediaBox.width * scale).rounded(.down), height: (mediaBox.height * scale).rounded(.down))
    }

    /// Una página a 2× para que el texto de un extracto se lea, sin pasar del lado mayor con que entra una foto. La foto se
    /// reduce después a ese mismo lado mayor.
    static func render(_ page: PDFPage, maxEdge: Int = PhotoIntake.currentIntakeMaxEdge()) -> UIImage {
        // `thumbnail(of:)` pinta a escala 1: el tamaño pedido son los píxeles que salen (medido en `PDFPageCeilingTests`).
        page.thumbnail(of: renderPixelSize(mediaBox: page.bounds(for: .mediaBox).size, maxEdge: maxEdge), for: .mediaBox)
    }

    // MARK: - El texto digital de una página (YAL-707)

    /// El texto de las primeras `count` páginas, o `nil` en las que no lo traen utilizable (escaneadas) y se leen por imagen.
    /// La contraseña solo abre el PDF aquí, como en `open`.
    static func digitalTexts(of data: Data, password: String?, count: Int) -> [String?] {
        guard let document = PDFDocument(data: data) else { return [] }
        if document.isLocked {
            guard let password, document.unlock(withPassword: password) else { return [] }
        }
        return (0..<min(count, document.pageCount)).map { index in
            document.page(at: index).flatMap { digitalText(of: $0) }
        }
    }

    static func digitalText(of page: PDFPage) -> String? {
        guard let text = columnText(of: page), isUsableStatementText(text) else { return nil }
        return text
    }

    /// El texto de la página con cada fila impresa en su línea y cada valor debajo de su columna. `PDFPage.string` a secas no
    /// vale: junta las columnas con un espacio, así que un cargo y un abono salen iguales, y si el banco dibujó la tabla por
    /// columnas devuelve primero todas las fechas y luego todos los importes (medido el 2026-12-22 con PDF inventados). Una
    /// descripción partida en dos líneas dentro de su celda se lee en su orden (`readingOrder`).
    /// `nil` si la página está girada o si una cifra no tiene sitio en ella: esa página se lee por imagen.
    static func columnText(of page: PDFPage) -> String? {
        guard page.rotation == 0, let raw = page.string, !raw.isEmpty else { return nil }
        let source = raw as NSString
        var words: [Word] = []
        var start = 0
        let blanks = CharacterSet.whitespacesAndNewlines
        while start < source.length {
            let blank = source.rangeOfCharacter(from: blanks, range: NSRange(location: start, length: source.length - start))
            let end = blank.location == NSNotFound ? source.length : blank.location
            if end > start {
                let range = NSRange(location: start, length: end - start)
                let text = source.substring(with: range)
                let box = page.selection(for: range)?.bounds(for: page) ?? .null
                if !box.isNull, box.width > 0, box.height > 0 {
                    words.append(Word(text: text, box: box))
                } else if text.contains(where: \.isNumber) {
                    return nil
                }
            }
            start = blank.location == NSNotFound ? source.length : blank.location + blank.length
        }
        guard let left = words.map(\.box.minX).min() else { return nil }
        // El ancho de una letra, el de la mitad de las palabras: el paso con que se cuentan los espacios.
        let widths = words.map { $0.box.width / CGFloat($0.text.count) }.sorted()
        let step = max(widths[widths.count / 2], 1)

        var rows: [(midY: CGFloat, words: [Word])] = []
        for word in words.sorted(by: { $0.box.midY > $1.box.midY }) {
            if let last = rows.last, last.midY - word.box.midY < word.box.height * 0.5 {
                rows[rows.count - 1].words.append(word)
            } else {
                rows.append((word.box.midY, [word]))
            }
        }
        return rows.flatMap { row in
            readingOrder(of: row.words, left: left, step: step).map { words in
                var line = ""
                var previousEnd: CGFloat?
                for word in words {
                    let column = Int(((word.box.minX - left) / step).rounded())
                    // Dos palabras seguidas del mismo texto llevan un espacio: las mayúsculas son más anchas que el paso.
                    let follows = previousEnd.map { word.box.minX - $0 < step * 1.5 } ?? false
                    let gap = follows ? 1 : max(line.isEmpty ? 0 : 1, column - line.count)
                    line += String(repeating: " ", count: gap) + word.text
                    previousEnd = word.box.maxX
                }
                return line
            }
        }.joined(separator: "\n")
    }

    private struct Word { let text: String; let box: CGRect }

    /// Las palabras de una fila, de izquierda a derecha y celda a celda. Una celda que el banco partió en dos líneas («CORP
    /// PERUANA DE / RESTAURANTES SAC») cae entera en la fila, y ordenada solo por su posición salía «CORP RESTAURANTES PERUANA
    /// DE SAC» (YAL-773): se lee línea a línea. Si seguida no cabe antes de la columna siguiente, lo que sobra va debajo, en su
    /// propia línea: correr un importe de columna cambiaría un cargo por un abono.
    private static func readingOrder(of row: [Word], left: CGFloat, step: CGFloat) -> [[Word]] {
        var cells: [[Word]] = []
        var end = -CGFloat.infinity
        var afterAmount = false
        for word in row.sorted(by: { $0.box.minX < $1.box.minX }) {
            // Un importe es siempre su propia celda: nunca se junta con el texto de al lado.
            let isAmount = word.text.contains(amountPattern)
            if cells.isEmpty || isAmount || afterAmount || word.box.minX - end >= step * 1.5 {
                cells.append([word])
                end = word.box.maxX
            } else {
                cells[cells.count - 1].append(word)
                end = max(end, word.box.maxX)
            }
            afterAmount = isAmount
        }
        func column(_ x: CGFloat) -> Int { Int(((x - left) / step).rounded()) }
        var line: [Word] = []
        var below: [[Word]] = []
        for (index, cell) in cells.enumerated() {
            let printed = printedLines(of: cell, step: step)
            let length = cell.reduce(cell.count - 1) { $0 + $1.text.count }
            let room = index + 1 < cells.count
                ? column(cells[index + 1][0].box.minX) - column(cell[0].box.minX) : Int.max
            if printed.count == 1 || length < room {
                line += printed.joined()
            } else {
                line += printed[0]
                below += printed.dropFirst()
            }
        }
        return [line] + below
    }

    /// Las líneas impresas de una celda. Solo hay más de una si dos palabras se pisan a lo ancho: en una misma línea no pueden.
    private static func printedLines(of cell: [Word], step: CGFloat) -> [[Word]] {
        var end = -CGFloat.infinity
        var overlaps = false
        for word in cell {
            if word.box.minX < end - step * 0.5 { overlaps = true }
            end = max(end, word.box.maxX)
        }
        guard overlaps else { return [cell] }
        var lines: [[Word]] = []
        for word in cell.sorted(by: { $0.box.midY > $1.box.midY }) {
            if let first = lines.last?.first, first.box.midY - word.box.midY < word.box.height * 0.2 {
                lines[lines.count - 1].append(word)
            } else {
                lines.append([word])
            }
        }
        return lines.map { line in line.sorted { $0.box.minX < $1.box.minX } }
    }

    /// ¿Sirve este texto para leer los movimientos? Tres filas o más con un importe y palabras, y que la mayoría de las filas
    /// con importe las tengan. Una portada, una página de condiciones o los restos de texto de un escaneo no llegan: van por
    /// imagen, como siempre.
    static func isUsableStatementText(_ text: String) -> Bool {
        let withAmount = text.split(separator: "\n").filter { $0.contains(amountPattern) }
        let complete = withAmount.filter { $0.contains(wordPattern) }
        return complete.count >= 3 && complete.count * 2 > withAmount.count
    }

    /// Un importe impreso: «1,234.56», «1.234,56», «120.40» o, sin decimales, con miles («12.500»). Una fecha «05.12.2025» no.
    private static var amountPattern: Regex<Substring> { /(?:^|[^\d.,\/])(?:\d{1,3}(?:[.,'’]\d{3})+(?:[.,]\d{2})?|\d+[.,]\d{2})(?![\d\/]|[.,]\d)/ }
    private static var wordPattern: Regex<Substring> { /\p{L}{2,}/ }

    // MARK: - La moneda de un mismo documento

    /// La moneda del documento, si sus páginas escriben UNA sola (ticket `pdf-statement-pages-without-currency-pick-no-account`).
    /// Muchos bancos escriben «S/» o «$» solo en el resumen de la primera página, y las de detalle vuelven con
    /// `currency: null`. Con dos monedas distintas escritas no hay una que heredar: `nil`.
    static func documentCurrency(_ pages: [VisionResponse]) -> String? {
        let written = Set(pages.flatMap(\.transactions).compactMap { transaction -> String? in
            guard let code = transaction.currency?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(),
                  !code.isEmpty else { return nil }
            return code
        })
        return written.count == 1 ? written.first : nil
    }

    /// Las páginas de UN mismo PDF con la moneda del documento puesta en los movimientos que volvieron sin ella. Nunca
    /// cambia una moneda que la página sí escribió, y sin una moneda única no toca nada. Va antes de crear los borradores:
    /// sin moneda, `DraftBuilder.chooseAccount` no encuentra cuenta.
    static func inheritingDocumentCurrency(_ pages: [VisionResponse]) -> [VisionResponse] {
        guard let currency = documentCurrency(pages) else { return pages }
        return pages.map { page in
            VisionResponse(
                imageType: page.imageType,
                transactions: page.transactions.map { transaction in
                    let hasCurrency = !(transaction.currency?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "").isEmpty
                    guard !hasCurrency else { return transaction }
                    return VisionTransaction(
                        amount: transaction.amount, date: transaction.date, merchant: transaction.merchant,
                        note: transaction.note, currency: currency, payment: transaction.payment,
                        account: transaction.account, merchantKind: transaction.merchantKind)
                },
                confidence: page.confidence)
        }
    }

    /// Las respuestas de una tanda con la moneda heredada DENTRO de cada PDF (card YAL-85): la hoja de la foto lee cada
    /// página por separado, y antes creaba los borradores página a página, sin la moneda que solo escribe el resumen.
    /// `document` es el PDF del que salió la página (`ImageFileBatch.pageDocuments`); una foto suelta (`nil`) no hereda
    /// nada, y dos PDF de la misma tanda no se mezclan. Mismo orden que la entrada.
    static func inheritingCurrencyPerDocument(_ pages: [(document: Int?, response: VisionResponse)]) -> [VisionResponse] {
        var byDocument: [Int: [Int]] = [:]
        for (position, page) in pages.enumerated() {
            guard let document = page.document else { continue }
            byDocument[document, default: []].append(position)
        }
        var result = pages.map(\.response)
        for positions in byDocument.values {
            let inherited = inheritingDocumentCurrency(positions.map { pages[$0].response })
            for (position, response) in zip(positions, inherited) { result[position] = response }
        }
        return result
    }
}

/// Los ficheros que se eligieron en Archivo o se soltaron, en orden, convertidos en las fotos que se van a leer: cada
/// imagen es una y cada página de PDF otra, hasta `limit` en total. Un PDF con contraseña DETIENE la tanda hasta que la
/// hoja la pide (`advance(password:)` otra vez con ella) o se salta (`skipLockedFile()`).
struct ImageFileBatch {
    enum File {
        case image(Data)
        case pdf(Data)
    }

    enum Step: Equatable {
        /// Ya no queda nada por abrir.
        case finished
        /// El primer fichero que queda es un PDF con contraseña. `wrongPassword` si ya se probó una y no lo abrió.
        case needsPassword(wrongPassword: Bool)
    }

    let limit: Int
    private var remaining: [File]
    /// Las fotos que se van a leer, en orden.
    private(set) var images: [UIImage] = []
    /// Las que son páginas de un PDF: una página sin movimientos (portada, condiciones) no se avisa como fallo.
    private(set) var documentPages: Set<ObjectIdentifier> = []
    /// De qué PDF de la tanda es cada página (0, 1…): sus páginas heredan la moneda que escribe una de ellas (YAL-85).
    private(set) var pageDocuments: [ObjectIdentifier: Int] = [:]
    private var openedDocuments = 0
    /// Páginas de PDF que no entraron en la tanda por el tope.
    private(set) var pagesLeftOut = 0
    /// PDFs con contraseña que la persona decidió no abrir.
    private(set) var skippedLockedFiles = 0
    /// Ficheros que no se pudieron abrir.
    private(set) var unreadableFiles = 0

    init(files: [File], limit: Int = PDFPageImport.maxPagesPerBatch) {
        self.remaining = files
        self.limit = limit
    }

    /// Abre lo que queda hasta acabar o hasta el siguiente PDF con contraseña. `password` vale solo para el PRIMER fichero
    /// que queda: el que la pidió.
    mutating func advance(password: String? = nil) -> Step {
        var password = password
        while let file = remaining.first {
            switch file {
            case .image(let data):
                remaining.removeFirst()
                // Como siempre: por encima del tope, una imagen suelta se deja fuera sin aviso.
                guard images.count < limit else { continue }
                if let image = PhotoIntake.image(from: data, maxEdge: PhotoIntake.currentIntakeMaxEdge()) {
                    images.append(image)
                } else {
                    unreadableFiles += 1
                }
            case .pdf(let data):
                switch PDFPageImport.open(data, password: password, room: limit - images.count) {
                case .needsPassword:
                    return .needsPassword(wrongPassword: false)
                case .wrongPassword:
                    return .needsPassword(wrongPassword: true)
                case .unreadable:
                    remaining.removeFirst()
                    unreadableFiles += 1
                case .pages(let pages, let totalPages):
                    remaining.removeFirst()
                    images.append(contentsOf: pages)
                    documentPages.formUnion(pages.map(ObjectIdentifier.init))
                    for page in pages { pageDocuments[ObjectIdentifier(page)] = openedDocuments }
                    openedDocuments += 1
                    pagesLeftOut += totalPages - pages.count
                }
            }
            password = nil
        }
        return .finished
    }

    /// La persona no quiso dar la contraseña: ese PDF se salta y la tanda sigue con lo demás.
    mutating func skipLockedFile() {
        guard case .pdf = remaining.first else { return }
        remaining.removeFirst()
        skippedLockedFiles += 1
    }
}
