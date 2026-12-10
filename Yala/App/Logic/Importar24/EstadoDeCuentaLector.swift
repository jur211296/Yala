//
//  EstadoDeCuentaLector.swift
//  Yala
//
//  La lectura de UN estado de cuenta en PDF, página a página, con las piezas de siempre: `ImageFileBatch` y
//  `PDFPageImport` lo abren (con contraseña, en el dispositivo), `ImageVisionService` lee cada página como una foto y
//  `VisionDraftFactory` hace los borradores. Lo que añade es lo que un estado de cuenta necesita y una foto suelta no:
//  saber qué página dio qué, volver a leer solo las que fallaron, y que las páginas de detalle hereden la moneda que el
//  resumen escribió (`PDFPageImport.inheritingDocumentCurrency`, ticket `pdf-statement-pages-without-currency-pick-no-account`).
//
//  Es la lectura que usará el conciliador de 2.4 (ticket `2026-12-07-maquetas-conciliador-2-4`): no sabe nada de la
//  bienvenida. Quien lee se inyecta (`Lectura`), así los tests y el XCUITest leen sin IA.
//

import SwiftData
import UIKit

@MainActor
@Observable
final class EstadoDeCuentaLector {

    /// Lee una página y devuelve lo que entendió. En producción, `ImageVisionService.analyze`.
    typealias Lectura = (_ imagen: UIImage, _ numero: Int) async throws -> VisionResponse

    /// Una página del documento: su imagen y lo que dio.
    struct Pagina {
        let numero: Int
        let imagen: UIImage
        var respuesta: VisionResponse?
        var estado: Importar24Logica.PaginaLeida?
    }

    /// Lo que sale de abrir el archivo.
    enum Apertura: Equatable {
        case abierto(paginas: Int, fuera: Int)
        case pideClave(claveIncorrecta: Bool)
        case ilegible
    }

    private(set) var paginas: [Pagina] = []
    /// Páginas que no entraron por el tope de 10 por tanda.
    private(set) var paginasFuera = 0
    @ObservationIgnored private var datos: Data?
    @ObservationIgnored private let lectura: Lectura
    @ObservationIgnored private let isConnected: () -> Bool

    init(leer: @escaping Lectura, isConnected: (() -> Bool)? = nil) {
        self.lectura = leer
        self.isConnected = isConnected ?? { NetworkMonitor.shared.isConnected }
    }

    /// La lectura de verdad: la de la hoja de la foto, con las monedas de la persona.
    static func lecturaDeProduccion(monedaPrincipal: String) -> Lectura {
        { imagen, _ in
            try await ImageVisionService.shared.analyze(
                image: imagen,
                currency: VisionCurrencyContext(mainCurrency: monedaPrincipal, accountCurrencies: []),
                accounts: [])
        }
    }

    // MARK: - Abrir

    /// Abre el PDF (o lo intenta con la contraseña). La contraseña no se guarda: solo sirve para pintar las páginas aquí.
    func abrir(_ data: Data, clave: String? = nil) -> Apertura {
        datos = data
        var lote = ImageFileBatch(files: [.pdf(data)])
        switch lote.advance(password: clave) {
        case .needsPassword(let incorrecta):
            return .pideClave(claveIncorrecta: incorrecta)
        case .finished:
            guard lote.unreadableFiles == 0, !lote.images.isEmpty else { return .ilegible }
            paginas = lote.images.enumerated().map { Pagina(numero: $0.offset + 1, imagen: $0.element) }
            paginasFuera = lote.pagesLeftOut
            return .abierto(paginas: paginas.count, fuera: paginasFuera)
        }
    }

    /// Abre fotos o capturas del estado de cuenta (el conciliador de 2.4): cada imagen es una página, con el mismo tope de
    /// 10 por tanda que el PDF.
    func abrirImagenes(_ imagenes: [Data]) -> Apertura {
        datos = nil
        var lote = ImageFileBatch(files: imagenes.map { .image($0) })
        switch lote.advance(password: nil) {
        case .needsPassword:
            return .ilegible
        case .finished:
            guard !lote.images.isEmpty else { return .ilegible }
            paginas = lote.images.enumerated().map { Pagina(numero: $0.offset + 1, imagen: $0.element) }
            // Una imagen suelta por encima del tope se queda fuera sin contarse en el lote: se cuenta aquí.
            paginasFuera = max(0, imagenes.count - lote.unreadableFiles - lote.images.count)
            return .abierto(paginas: paginas.count, fuera: paginasFuera)
        }
    }

    // MARK: - Leer

    /// Lee las páginas pedidas (todas, o solo las que fallaron). Una página leída antes no se vuelve a pedir: cada página
    /// gasta un uso de foto en la pasarela.
    func leer(paginas numeros: [Int]? = nil, alEmpezarPagina: (Int) -> Void = { _ in }) async {
        let pedidas = numeros ?? paginas.map(\.numero)
        var cortar: ImageEntryFailure?
        for numero in pedidas {
            guard let indice = paginas.firstIndex(where: { $0.numero == numero }) else { continue }
            if let cortar {
                paginas[indice].estado = .fallo(cortar)
                continue
            }
            alEmpezarPagina(numero)
            do {
                let respuesta = try await lectura(paginas[indice].imagen, numero)
                let utiles = respuesta.transactions.filter { $0.amount != nil }
                if respuesta.imageType == "unknown" || utiles.isEmpty {
                    paginas[indice].respuesta = nil
                    paginas[indice].estado = .vacia
                } else {
                    paginas[indice].respuesta = respuesta
                    paginas[indice].estado = .leida(registros: utiles.count)
                }
            } catch let error as VisionError {
                let fallo = ImageEntryFlowLogic.failure(for: error, isConnected: isConnected())
                paginas[indice].estado = .fallo(fallo)
                if ImageEntryFlowLogic.skipsRemainingReads(after: fallo) { cortar = fallo }
            } catch {
                paginas[indice].estado = .fallo(ImageEntryFlowLogic.failure(forUnknownErrorWhenConnected: isConnected()))
            }
        }
    }

    /// El final de la lectura, con las páginas en orden.
    var desenlace: Importar24Logica.Desenlace {
        Importar24Logica.desenlace(paginas.map { $0.estado ?? .vacia })
    }

    /// Las respuestas leídas, ya con la moneda del documento heredada.
    var respuestas: [VisionResponse] {
        PDFPageImport.inheritingDocumentCurrency(paginas.compactMap(\.respuesta))
    }

    /// La moneda que escribe el documento, si es una sola.
    var monedaDelDocumento: String? {
        PDFPageImport.documentCurrency(paginas.compactMap(\.respuesta))
    }

    /// Los borradores de lo leído, sin insertar: el que llama decide dónde van.
    func borradores(context: ModelContext) -> [InboxDraft] {
        respuestas.flatMap { VisionDraftFactory.makeDrafts(from: $0, rawText: nil, context: context) }
    }

    /// Las fechas leídas, para «Del 1 al 30 de noviembre».
    var rangoDeFechas: ClosedRange<Date>? {
        let formato = DateFormatter()
        formato.calendar = Calendar(identifier: .gregorian)
        formato.locale = Locale(identifier: "en_US_POSIX")
        formato.dateFormat = "yyyy-MM-dd"
        let fechas = respuestas.flatMap(\.transactions).compactMap { $0.date.flatMap(formato.date(from:)) }
        guard let primera = fechas.min(), let ultima = fechas.max() else { return nil }
        return primera...ultima
    }
}
