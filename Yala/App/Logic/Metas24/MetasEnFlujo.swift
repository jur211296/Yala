//
//  MetasEnFlujo.swift
//  Yala
//
//  «Para metas» en el Flujo de caja (Metas 2.4, `metas_flujo: A`): lo que tus metas apartan en el mes y lo que te queda
//  después, y las metas que llegan ese mes. Resta solo en la sección: el dinero apartado sigue en la cuenta, así que el
//  motor del flujo, el hero y el saldo proyectado no cambian (Jürgen, 10-dic-2026, vía el bot).
//

import Foundation

enum MetasEnFlujo {
    struct Mes: Equatable {
        /// Lo que apartan las metas ese mes, en la divisa del plan.
        let paraMetas: Double
        /// El neto del mes menos lo apartado.
        let despues: Double
        /// «≈» en «Para metas»: lo convertido con una tasa no exacta pesa en la cifra (`ApproximateMarkThreshold`).
        let aproximado: Bool
        /// «≈» en «Después de tus metas», con su propio denominador: el valor absoluto de lo que queda.
        let despuesAproximado: Bool
        /// Los nombres de las metas que llegan ese mes.
        let llegan: [String]
    }

    /// Lo que hace falta de cada meta, sin la foto entera.
    struct Meta {
        let calculo: MetasCalculo.Meta
        let nombre: String
        let divisa: String
        let cumplida: Bool
        let llegas: MetasCalculo.Mes?
    }

    static func mes(
        _ fecha: Date, neto: Double, foto: MetasServicio.Foto, divisa: String,
        convertir: (Double, String) -> Conversion, hoy: Date = .now, calendar: Calendar = .current
    ) -> Mes? {
        let metas = zip(foto.filas, foto.metas).map { fila, calculo in
            Meta(calculo: calculo, nombre: fila.nombre, divisa: fila.divisa, cumplida: fila.cumplida, llegas: fila.llegas)
        }
        return mes(fecha, neto: neto, metas: metas, estado: foto.estado, divisa: divisa, convertir: convertir, hoy: hoy,
                   calendar: calendar)
    }

    /// Un importe convertido a la divisa del plan, y si la tasa con que salió es exacta.
    struct Conversion: Equatable {
        let valor: Double
        let exacta: Bool
    }

    /// `nil` si no hay metas activas o ese mes no aparta nada ni llega ninguna. Una meta cumplida deja de apartar.
    static func mes(
        _ fecha: Date, neto: Double, metas: [Meta], estado: MetasCalculo.Estado, divisa: String,
        convertir: (Double, String) -> Conversion, hoy: Date = .now, calendar: Calendar = .current
    ) -> Mes? {
        let mes = MetasCalculo.Mes.de(fecha, calendar: calendar)
        let activas = metas.filter { !$0.cumplida }
        guard !activas.isEmpty else { return nil }
        var total = 0.0
        // Σ|convertido con una tasa no exacta|: una conversión con la tasa exacta no hace dudosa la cifra.
        var dudoso = 0.0
        for meta in activas {
            let centimos = MetasCalculo.paraMetas(mes: mes, metas: [meta.calculo], estado: estado, hoy: hoy,
                                                  calendar: calendar)
            guard centimos > 0 else { continue }
            let importe = MetasCalculo.importe(centimos)
            if meta.divisa == divisa {
                total += importe
            } else {
                let convertido = convertir(importe, meta.divisa)
                total += convertido.valor
                if !convertido.exacta { dudoso += abs(convertido.valor) }
            }
        }
        let llegan = activas.filter { $0.llegas == mes }.map(\.nombre)
        guard total > 0.004 || !llegan.isEmpty else { return nil }
        let despues = neto - total
        return Mes(
            paraMetas: total, despues: despues,
            aproximado: ApproximateMarkThreshold.marks(approximate: dudoso, total: total),
            despuesAproximado: ApproximateMarkThreshold.marks(approximate: dudoso, total: abs(despues)),
            llegan: llegan
        )
    }
}
