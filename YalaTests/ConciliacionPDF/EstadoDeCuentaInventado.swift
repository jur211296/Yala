//
//  EstadoDeCuentaInventado.swift
//  YalaTests
//
//  Estados de cuenta INVENTADOS en PDF para las pruebas de YAL-707: A4, con texto digital seleccionable en columnas, o
//  escaneados (una imagen sin texto). Ningún comercio, importe ni fecha sale de un estado de cuenta real.
//

import UIKit

enum EstadoDeCuentaInventado {
    static let clave = "clave-inventada"
    private static let hoja = CGRect(x: 0, y: 0, width: 595, height: 842)

    enum Pagina {
        /// Una tabla con fecha, descripción, cargo, abono y saldo. Cada séptima fila es un abono.
        case tabla(filas: Int)
        /// La misma tabla, dibujada columna a columna como hacen algunos bancos.
        case tablaPorColumnas(filas: Int)
        /// La misma tabla, como la deja un escáner: una imagen.
        case escaneada(filas: Int)
        /// Texto digital sin movimientos.
        case portada
    }

    static func pdf(_ paginas: [Pagina], conClave: Bool = false) -> Data {
        let formato = UIGraphicsPDFRendererFormat()
        if conClave {
            formato.documentInfo = [
                kCGPDFContextUserPassword as String: clave,
                kCGPDFContextOwnerPassword as String: clave,
            ]
        }
        return UIGraphicsPDFRenderer(bounds: hoja, format: formato).pdfData { contexto in
            for pagina in paginas {
                contexto.beginPage()
                switch pagina {
                case .tabla(let filas): pintar(tabla(filas), porColumnas: false)
                case .tablaPorColumnas(let filas): pintar(tabla(filas), porColumnas: true)
                case .escaneada(let filas):
                    UIGraphicsImageRenderer(size: hoja.size).image { _ in
                        UIColor.white.setFill()
                        UIRectFill(hoja)
                        pintar(tabla(filas), porColumnas: false)
                    }.draw(in: hoja)
                case .portada:
                    pintar([[(40, "BANCO INVENTADO")], [(40, "Condiciones generales de la cuenta de prueba")]], porColumnas: false)
                }
            }
        }
    }

    static func esAbono(_ fila: Int) -> Bool { fila.isMultiple(of: 7) }
    static func importe(_ fila: Int) -> String { "\(fila + 10).50" }

    private static func tabla(_ filas: Int) -> [[(x: CGFloat, texto: String)]] {
        [[(30, "FECHA"), (90, "DESCRIPCION"), (330, "CARGO"), (410, "ABONO"), (500, "SALDO")]] + (0..<filas).map { fila in
            let dia = fila % 28 + 1
            return [(30, (dia < 10 ? "0" : "") + "\(dia)/11"), (90, "COMERCIO INVENTADO \(fila)"),
                    (esAbono(fila) ? 410 : 330, importe(fila)), (500, "\(fila + 1),000.00")]
        }
    }

    private static func pintar(_ lineas: [[(x: CGFloat, texto: String)]], porColumnas: Bool) {
        let letra: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 7), .foregroundColor: UIColor.black]
        var trozos = lineas.enumerated().flatMap { fila, linea in linea.map { (x: $0.x, y: 20 + CGFloat(fila) * 12, texto: $0.texto) } }
        if porColumnas { trozos.sort { ($0.x, $0.y) < ($1.x, $1.y) } }
        for trozo in trozos { trozo.texto.draw(at: CGPoint(x: trozo.x, y: trozo.y), withAttributes: letra) }
    }
}
