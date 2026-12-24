//
//  EstadoDeCuentaLector.swift
//  Yala
//
//  La lectura de UN estado de cuenta en PDF, página a página, con las piezas de siempre: `ImageFileBatch` y
//  `PDFPageImport` lo abren (con contraseña, en el dispositivo), `ImageVisionService` lee cada página por su texto digital o,
//  si está escaneada, por su imagen (YAL-707, hasta tres a la vez), y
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

    /// Lee una página y devuelve lo que entendió. En producción, `ImageVisionService.analyzeStatementPage`.
    typealias Lectura = (_ contenido: Contenido, _ numero: Int) async throws -> VisionResponse

    /// Lo que se puede mandar de una página: su texto digital, si el PDF lo trae, y siempre su imagen.
    struct Contenido {
        let texto: String?
        let imagen: UIImage
    }

    /// Una página del documento: su contenido y lo que dio.
    struct Pagina {
        let numero: Int
        let contenido: Contenido
        var respuesta: VisionResponse?
        var estado: Importar24Logica.PaginaLeida?
        /// Falló porque se agotó la espera: volver a leerla tiene sentido, y no se dice que «no se lee bien».
        var seAgotoElTiempo = false

        /// Ya dio su respuesta, aunque fuera sin registros: volver a pedirla gastaría otro uso.
        var yaLeida: Bool {
            switch estado {
            case .leida, .vacia: true
            case .fallo, nil: false
            }
        }
    }

    /// Cuántas páginas se leen a la vez. La tanda entera (10) cabe en la ráfaga de Pro del gateway (15 por minuto).
    nonisolated static let paginasALaVez = 3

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
    @ObservationIgnored private let aLaVez: Int
    @ObservationIgnored private let avisarFallo: (_ detalle: String) -> Void

    init(
        leer: @escaping Lectura, isConnected: (() -> Bool)? = nil, aLaVez: Int = EstadoDeCuentaLector.paginasALaVez,
        avisarFallo: ((_ detalle: String) -> Void)? = nil
    ) {
        self.lectura = leer
        self.isConnected = isConnected ?? { NetworkMonitor.shared.isConnected }
        self.aLaVez = max(1, aLaVez)
        self.avisarFallo = avisarFallo ?? { MetricsService.canaryOnce(.aiEntryReadFailed, key: $0, detail: $0) }
    }

    /// La lectura de verdad: las reglas de la hoja de la foto, con las monedas de la persona.
    static func lecturaDeProduccion(monedaPrincipal: String) -> Lectura {
        { contenido, _ in
            try await ImageVisionService.shared.analyzeStatementPage(
                text: contenido.texto, image: contenido.imagen,
                currency: VisionCurrencyContext(mainCurrency: monedaPrincipal, accountCurrencies: []))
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
            var textos = PDFPageImport.digitalTexts(of: data, password: clave, count: lote.images.count)
            // Un texto que no se sabe de qué página es no vale: todas por imagen.
            if textos.count != lote.images.count { textos = lote.images.map { _ in nil } }
            paginas = zip(lote.images, textos).enumerated().map { indice, pagina in
                Pagina(numero: indice + 1, contenido: Contenido(texto: pagina.1, imagen: pagina.0))
            }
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
            paginas = lote.images.enumerated().map {
                Pagina(numero: $0.offset + 1, contenido: Contenido(texto: nil, imagen: $0.element))
            }
            // Una imagen suelta por encima del tope se queda fuera sin contarse en el lote: se cuenta aquí.
            paginasFuera = max(0, imagenes.count - lote.unreadableFiles - lote.images.count)
            return .abierto(paginas: paginas.count, fuera: paginasFuera)
        }
    }

    // MARK: - Leer

    /// Lee las páginas pedidas (todas, o solo las que fallaron), hasta `aLaVez` a la vez, cada resultado en su página. Una
    /// página leída antes no se vuelve a pedir: cada página gasta un uso de foto en la pasarela.
    ///
    /// `alAvanzar` recibe la página que se enseña como «en curso»: la primera pedida al empezar y la siguiente cada vez que
    /// termina una, así que solo avanza aunque terminen fuera de orden.
    func leer(paginas numeros: [Int]? = nil, alAvanzar: (Int) -> Void = { _ in }) async {
        let pedidas = paginas
            .filter { !$0.yaLeida && (numeros?.contains($0.numero) ?? true) }
            .map(\.numero)
        guard let primera = pedidas.first else { return }
        alAvanzar(primera)
        await withTaskGroup(of: ImageEntryFailure?.self) { grupo in
            var porPedir = pedidas[...]
            var terminadas = 0
            for numero in porPedir.prefix(aLaVez) {
                grupo.addTask { @MainActor in await self.leerPagina(numero) }
            }
            porPedir = porPedir.dropFirst(aLaVez)
            while let fallo = await grupo.next() {
                terminadas += 1
                if terminadas < pedidas.count { alAvanzar(pedidas[terminadas]) }
                if let fallo, Self.cortaElResto(fallo) {
                    // Las que faltan por pedir fallarían igual. Las que ya van en camino terminan y se quedan con lo suyo.
                    for numero in porPedir { anotar(numero, estado: .fallo(fallo)) }
                    porPedir = []
                }
                if let numero = porPedir.popFirst() {
                    grupo.addTask { @MainActor in await self.leerPagina(numero) }
                }
            }
        }
    }

    /// Lee una página y la deja anotada. Devuelve su fallo, si lo hubo.
    private func leerPagina(_ numero: Int) async -> ImageEntryFailure? {
        guard let contenido = paginas.first(where: { $0.numero == numero })?.contenido else { return nil }
        do {
            let respuesta = try await lectura(contenido, numero)
            let utiles = respuesta.imageType == "unknown" ? [] : respuesta.transactions.filter { $0.amount != nil }
            // Una página puede traer solo la tabla de compras en cuotas (YAL-715).
            let registros = utiles.count + respuesta.installments.filter { $0.importeDelMes != nil }.count
            if registros == 0 {
                anotar(numero, estado: .vacia)
            } else {
                anotar(numero, estado: .leida(registros: registros), respuesta: respuesta)
            }
            return nil
        } catch {
            let error = (error as? VisionError) ?? .networkError(error)
            let fallo = ImageEntryFlowLogic.failure(for: error, isConnected: isConnected())
            let porTiempo = fallo == .generic && ImageEntryFlowLogic.isTimeout(error)
            anotar(numero, estado: .fallo(fallo), seAgotoElTiempo: porTiempo)
            let camino: ImageEntryFlowLogic.CanaryPath = contenido.texto == nil ? .statementImage : .statementText
            if !Task.isCancelled, let detalle = ImageEntryFlowLogic.canaryDetail(for: error, path: camino) {
                avisarFallo(detalle)
            }
            return fallo
        }
    }

    private func anotar(
        _ numero: Int, estado: Importar24Logica.PaginaLeida, respuesta: VisionResponse? = nil, seAgotoElTiempo: Bool = false
    ) {
        guard let indice = paginas.firstIndex(where: { $0.numero == numero }) else { return }
        paginas[indice].respuesta = respuesta
        paginas[indice].estado = estado
        paginas[indice].seAgotoElTiempo = seAgotoElTiempo
    }

    /// Sin cupo, como en la hoja de la foto; y sin conexión, que aquí dejaría a cada página esperando para nada.
    private static func cortaElResto(_ fallo: ImageEntryFailure) -> Bool {
        fallo == .noConnection || ImageEntryFlowLogic.skipsRemainingReads(after: fallo)
    }

    /// Las páginas que fallaron porque se agotó la espera.
    var paginasPorTiempo: [Int] {
        paginas.filter(\.seAgotoElTiempo).map(\.numero)
    }

    /// Las páginas que fallaron, por lo que sea.
    var paginasFallidas: [Int] {
        paginas.compactMap { pagina in
            if case .fallo = pagina.estado { return pagina.numero }
            return nil
        }
    }

    /// El final de la lectura, con las páginas en orden.
    var desenlace: Importar24Logica.Desenlace {
        Importar24Logica.desenlace(paginas.map { $0.estado ?? .vacia })
    }

    /// Las respuestas leídas, ya con la moneda del documento heredada (también sus cuotas, que la herencia no conoce).
    var respuestas: [VisionResponse] {
        let leidas = paginas.compactMap(\.respuesta)
        let moneda = PDFPageImport.documentCurrency(leidas)
        return zip(leidas, PDFPageImport.inheritingDocumentCurrency(leidas)).map { leida, heredada in
            var respuesta = heredada
            respuesta.installments = leida.installments.map { cuota in
                var cuota = cuota
                if (cuota.currency ?? "").trimmingCharacters(in: .whitespaces).isEmpty { cuota.currency = moneda }
                return cuota
            }
            return respuesta
        }
    }

    /// Las filas de la tabla de compras en cuotas de todas las páginas.
    var cuotas: [VisionInstallment] { respuestas.flatMap(\.installments) }

    /// La moneda que escribe el documento, si es una sola.
    var monedaDelDocumento: String? {
        PDFPageImport.documentCurrency(paginas.compactMap(\.respuesta))
    }

    /// Los borradores de lo leído, sin insertar: el que llama decide dónde van. «Empieza con tu último mes» no compara
    /// nada: ahí la cuota del mes de la tabla de cuotas entra como un gasto más, salvo que ya esté entre los movimientos.
    func borradores(context: ModelContext) -> [InboxDraft] {
        let respuestas = respuestas
        var borradores = respuestas.flatMap { VisionDraftFactory.makeDrafts(from: $0, rawText: nil, context: context) }
        let movimientos = respuestas.flatMap(\.transactions)
        let sueltas = ConciliadorTarjeta.unir(cuotas, con: movimientos).cuotas.filter { !$0.enMovimientos }.map { cuota in
            VisionTransaction(
                amount: -cuota.importe, date: movimientos.compactMap(\.date).max() ?? cuota.origen.purchaseDate,
                merchant: cuota.origen.merchant, note: nil, currency: cuota.origen.currency, merchantKind: cuota.origen.merchantKind)
        }
        if let confianza = respuestas.first?.confidence, !sueltas.isEmpty {
            borradores += VisionDraftFactory.makeDrafts(
                from: VisionResponse(imageType: "list", transactions: sueltas, confidence: confianza), rawText: nil,
                context: context)
        }
        return borradores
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
