//
//  L10n+BoletaSinFoto.swift
//  Yala
//
//  Los textos de dividir una boleta sin foto (YAL-942): elegir entre foto, dictar o escribir, y la línea con su nombre y su
//  monto. Viven en la tabla de siempre, `DividirBoleta.strings`, en los 16 idiomas.
//

import Foundation

extension L10n.DividirBoleta {
    /// «¿Cómo quieres pasar la boleta?»
    static var originQuestion: String { string("dividirBoleta.origin.question") }
    /// «Foto»
    static var originPhoto: String { string("dividirBoleta.origin.photo") }
    /// «Dictar»
    static var originDictate: String { string("dividirBoleta.origin.dictate") }
    /// «Di cada producto con su precio.»
    static var originDictateHint: String { string("dividirBoleta.origin.dictateHint") }
    /// «Escribir»
    static var originWrite: String { string("dividirBoleta.origin.write") }
    /// «Agrega las líneas una por una.»
    static var originWriteHint: String { string("dividirBoleta.origin.writeHint") }
    /// «Boleta dictada»
    static var dictatedTitle: String { string("dividirBoleta.dictated.title") }
    /// «Yala arma las líneas al tocar Repartir»
    static var dictatedPending: String { string("dividirBoleta.dictated.pending") }
    /// «Dictar otra vez»
    static var dictatedAgain: String { string("dividirBoleta.dictated.again") }
    /// «Lo que dictaste»
    static var dictatedSection: String { string("dividirBoleta.dictated.section") }
    /// «Corrige lo que haga falta antes de repartir.»
    static var dictatedFooter: String { string("dividirBoleta.dictated.footer") }
    /// «Di cada producto con su precio y, si quieres, quién lo paga.»
    static var dictatedHint: String { string("dividirBoleta.dictated.hint") }
    /// «Leyendo lo que dictaste…»
    static var dictatedReading: String { string("dividirBoleta.dictated.reading") }
    /// «Boleta escrita»
    static var writtenTitle: String { string("dividirBoleta.written.title") }
    /// «Las líneas van en la siguiente pantalla»
    static var writtenDetail: String { string("dividirBoleta.written.detail") }
    /// «Escribir las líneas»
    static var writtenNext: String { string("dividirBoleta.written.next") }
    /// «Agregar línea»
    static var lineAdd: String { string("dividirBoleta.line.add") }
    /// «Nueva línea»
    static var lineNewTitle: String { string("dividirBoleta.line.newTitle") }
    /// «Producto»
    static var lineProduct: String { string("dividirBoleta.line.product") }
    /// «Ej.: Pizza»
    static var lineProductExample: String { string("dividirBoleta.line.productExample") }
    /// «Monto»
    static var linePrice: String { string("dividirBoleta.line.price") }
    /// «Guardar y agregar otra»
    static var lineSaveAndAdd: String { string("dividirBoleta.line.saveAndAdd") }
    /// «Toca para cambiar el nombre, el monto o quién la paga.»
    static var lineEditHint: String { string("dividirBoleta.line.editHint") }
    /// «Agrega cada producto con su monto.»
    static var lineEmptyFooter: String { string("dividirBoleta.line.emptyFooter") }
}
