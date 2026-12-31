//
//  ComparativaCSV.swift
//  Yala
//
//  EST-58 (YAL-891): la Comparativa de Reportes en un archivo, con las mismas columnas que el de Yala web
//  (`csvComparativa` en `webapp/src/client/app/Reportes.tsx`). Un gasto va sin signo, como en su fila; «Te quedó», con el
//  suyo, porque el nombre no cambia. Los importes salen aunque el ojo esté puesto: es un archivo que la persona pide.
//

import Foundation

nonisolated enum ComparativaCSV {

    /// Una fila ya resuelta: lo que hace falta de `PivotNode`, sin la vista.
    struct Fila: Equatable {
        /// 1 para la fila raíz, como en la web.
        let nivel: Int
        let nombre: String
        let divisa: String
        let actual: Double
        let anterior: Double?
        let variacion: Double?
    }

    struct Neto: Equatable {
        let actual: Double
        let anterior: Double?
        let variacion: Double?
        let divisa: String
    }

    struct Textos: Equatable {
        let nivel: String
        let nombre: String
        let divisa: String
        let actual: String
        let anterior: String
        let cambio: String
        let neto: String
    }

    /// El archivo entero. `periodoAnterior` nulo («Todo el tiempo») quita las tres columnas de la comparación; `neto` nulo
    /// («Solo gastos», que no enseña «Te quedó»), la última fila.
    @MainActor static func texto(
        filas: [Fila], neto: Neto?, periodo: String, periodoAnterior: String?, textos: Textos
    ) -> String {
        var cabecera = [textos.nivel, textos.nombre, textos.divisa, "\(textos.actual) (\(periodo))"]
        if let periodoAnterior {
            cabecera += ["\(textos.anterior) (\(periodoAnterior))", textos.cambio, "%"]
        }
        let compara = periodoAnterior != nil
        var lineas = [cabecera]
        for fila in filas {
            // El cambio es la resta de las dos cifras escritas al lado, ya redondeadas.
            let cambio = fila.anterior.map { redondeado(fila.actual) - redondeado($0) }
            lineas.append([String(fila.nivel), fila.nombre, fila.divisa, dos(fila.actual)]
                + (compara ? [dos(fila.anterior), dos(cambio), dos(fila.variacion)] : []))
        }
        if let neto {
            lineas.append(["", textos.neto, neto.divisa, dos(neto.actual)]
                + (compara ? [dos(neto.anterior), dos(neto.anterior.map { neto.actual - $0 }), dos(neto.variacion)] : []))
        }
        let cuerpo = lineas.map { linea in linea.map { TransactionsExportService.csvEscaped($0) }.joined(separator: ",") }
        return "\u{FEFF}" + cuerpo.joined(separator: "\n") + "\n"
    }

    /// Dos decimales con punto, sin «-0.00»; vacío si no hay cifra.
    static func dos(_ valor: Double?) -> String {
        guard let valor, valor.isFinite else { return "" }
        let texto = String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), valor)
        return texto == "-0.00" ? "0.00" : texto
    }

    private static func redondeado(_ valor: Double) -> Double { (valor * 100).rounded() / 100 }
}

extension ComparativaCSV.Fila {
    /// La fila tal como la pinta la tabla: un gasto, sin signo; sin divisa propia, la principal.
    init(_ fila: PivotFlatRow, divisaPrincipal: String) {
        let signo: Double = fila.node.isIncome ? 1 : -1
        self.init(
            nivel: fila.level + 1,
            nombre: fila.node.label,
            divisa: fila.node.currencyCode ?? divisaPrincipal,
            actual: fila.node.amount * signo,
            anterior: fila.node.previousAmount.map { $0 * signo },
            variacion: fila.node.variation
        )
    }
}

extension ComparativaCSV.Textos {
    static var deLaApp: Self {
        .init(
            nivel: ComparativaSimpleText.string("csv.level"),
            nombre: ComparativaSimpleText.string("csv.name"),
            divisa: ComparativaSimpleText.string("csv.currency"),
            actual: ComparativaSimpleText.string("csv.current"),
            anterior: ComparativaSimpleText.string("csv.previous"),
            cambio: ComparativaSimpleText.string("csv.change"),
            neto: ComparativaSimpleText.string("csv.net")
        )
    }
}

extension ComparativaCSV {
    /// Escribe el archivo en la carpeta temporal, protegido con el teléfono bloqueado, como las demás exportaciones.
    static func escribir(_ texto: String, nombre: String, fecha: Date = .now) throws -> URL {
        let archivo = ExportRecordsLogic.fileName(
            stem: nombre, date: fecha, locale: AppLocale.current, fileExtension: "csv")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(archivo)
        try Data(texto.utf8).write(to: url, options: [.atomic, .completeFileProtection])
        return url
    }
}
