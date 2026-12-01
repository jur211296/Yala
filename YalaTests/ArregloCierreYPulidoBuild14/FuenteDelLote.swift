//
//  FuenteDelLote.swift
//  YalaTests
//
//  Lectura del código de producción para las pruebas de cableado del lote «cierre al abrir y pulidos de la build 14».
//

import Foundation
import Testing

enum FuenteDelLote {
    static var raiz: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()  // ArregloCierreYPulidoBuild14/
            .deletingLastPathComponent()  // YalaTests/
            .deletingLastPathComponent()  // raíz del repo
    }

    /// El fichero sin las líneas de comentario: documentar lo que el test busca no lo pone en verde.
    static func codigo(_ ruta: String) throws -> String {
        try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8)
            .split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }

    /// El cuerpo entre la llave que sigue al marcador y la que la cierra.
    static func cuerpo(de marcador: String, en fuente: String) throws -> String {
        let inicio = try #require(fuente.range(of: marcador), "marcador no encontrado: \(marcador)")
        var profundidad = 0
        var dentro = false
        var resultado = ""
        for caracter in fuente[inicio.lowerBound...] {
            resultado.append(caracter)
            if caracter == "{" { profundidad += 1; dentro = true }
            if caracter == "}" {
                profundidad -= 1
                if dentro && profundidad == 0 { break }
            }
        }
        return resultado
    }
}
