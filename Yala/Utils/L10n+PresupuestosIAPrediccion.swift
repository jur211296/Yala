//
//  L10n+PresupuestosIAPrediccion.swift
//  Yala
//
//  Los textos de la predicción del cierre del mes (Presupuestos y avisos con IA 2.4, lote 1): la fila y la hoja de una
//  línea del Flujo de caja y la fila y el detalle de un presupuesto (`prediccion.*` en `PresupuestosIAPrediccion.strings`,
//  los 16 idiomas), leídos con el idioma de la app (variante → padre → main → la clave), como `L10n.FlujoProyeccion`.
//  Es cálculo del teléfono: ningún texto habla como la IA.
//

import Foundation

extension L10n {
    enum PresupuestosIAPrediccion {
        static let tabla = "PresupuestosIAPrediccion"

        /// Todas las claves de la tabla (las fija `PrediccionGastoTextosTests`).
        static let claves = [
            "prediccion.cierras",
            "prediccion.entre",
            "prediccion.sobre",
            "prediccion.debajo",
            "prediccion.justo",
            "prediccion.poca.uno",
            "prediccion.poca.varios",
            "prediccion.rango",
            "prediccion.pista.uno",
            "prediccion.pista.varios",
            "prediccion.pagos.fila",
            "prediccion.pagos.titulo",
            "prediccion.pagos.detalle",
            "prediccion.sinHistoria.aviso",
            "prediccion.sinHistoria.titulo",
            "prediccion.sinHistoria.detalle",
            "prediccion.sinHistoria.presupuesto",
            "prediccion.deDonde.titulo",
            "prediccion.deDonde.base",
            "prediccion.deDonde.dias",
            "prediccion.deDonde.aislado.uno",
            "prediccion.deDonde.aislado.varios",
            "prediccion.deDonde.recta",
            "prediccion.paraLlegar",
            "prediccion.barra",
            "prediccion.dia.1",
            "prediccion.dia.2",
            "prediccion.dia.3",
            "prediccion.dia.4",
            "prediccion.dia.5",
            "prediccion.dia.6",
            "prediccion.dia.7",
        ]

        static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
            let sentinel = "__YALA_MISSING__"
            var value = resolution.bundle.localizedString(forKey: key, value: sentinel, table: tabla)
            if value == sentinel, let parent = resolution.parentBundle {
                value = parent.localizedString(forKey: key, value: sentinel, table: tabla)
            }
            if value == sentinel {
                value = Bundle.main.localizedString(forKey: key, value: sentinel, table: tabla)
            }
            return value == sentinel ? key : value
        }

        private static func s(_ key: String) -> String { string("prediccion.\(key)") }
        private static func f(_ key: String, _ args: CVarArg...) -> String {
            String(format: s(key), locale: AppLocale.current, arguments: args)
        }

        /// «Cierras en ~S/ 1,160.00».
        static func cierras(_ monto: String) -> String { f("cierras", monto) }
        /// «Cierras entre S/ 950.00 y S/ 1,450.00».
        static func entre(_ minimo: String, _ maximo: String) -> String { f("entre", minimo, maximo) }
        /// «S/ 260.00 sobre lo planeado».
        static func sobre(_ monto: String) -> String { f("sobre", monto) }
        /// «S/ 140.00 por debajo».
        static func debajo(_ monto: String) -> String { f("debajo", monto) }
        /// «Justo en lo planeado».
        static var justo: String { s("justo") }
        /// «Poca certeza: solo tienes un mes de registros.» / «… 2 meses de registros.»
        static func pocaCerteza(meses: Int) -> String { meses <= 1 ? s("poca.uno") : f("poca.varios", meses) }
        /// «Rango probable: S/ 1,040.00 a S/ 1,280.00, con 3 meses de historia.»
        static func rango(_ minimo: String, _ maximo: String, meses: Int) -> String { f("rango", minimo, maximo, meses) }
        /// «Con un solo mes de registros, tómalo como una pista.»
        static func pista(meses: Int) -> String { meses <= 1 ? s("pista.uno") : s("pista.varios") }
        /// «Cierra en S/ 379.80: pagos planificados».
        static func pagosFila(_ monto: String) -> String { f("pagos.fila", monto) }
        /// «Cierra en S/ 379.80».
        static func pagosTitulo(_ monto: String) -> String { f("pagos.titulo", monto) }
        /// «Son pagos planificados: entran por su monto y su fecha.»
        static var pagosDetalle: String { s("pagos.detalle") }
        /// «Desde el 1 de enero, con un mes completo de registros, cada línea te dice cómo cierra el mes.»
        static func sinHistoriaAviso(_ fecha: String) -> String { f("sinHistoria.aviso", fecha) }
        /// «Aún no te digo cómo cierra».
        static var sinHistoriaTitulo: String { s("sinHistoria.titulo") }
        /// «Con un mes completo de registros, desde el 1 de enero.»
        static func sinHistoriaDetalle(_ fecha: String) -> String { f("sinHistoria.detalle", fecha) }
        /// «Desde el 1 de enero, con un mes completo de registros, aquí verás cómo cierras.»
        static func sinHistoriaPresupuesto(_ fecha: String) -> String { f("sinHistoria.presupuesto", fecha) }
        /// «De dónde sale.»
        static var deDondeTitulo: String { s("deDonde.titulo") }
        /// «Lo que llevas más lo que sueles gastar del 15 al 31.»
        static func deDondeBase(desde: Int, hasta: Int) -> String { f("deDonde.base", desde, hasta) }
        /// «Tus viernes y sábados pesan 58 %.»
        static func deDondeDias(_ primero: String, _ segundo: String, porcentaje: Int) -> String {
            f("deDonde.dias", primero, segundo, porcentaje)
        }
        /// «No cuenta un gasto que no se repite: S/ 3,000.00 del 12 de octubre.»
        static func deDondeAislado(_ monto: String, fecha: String) -> String { f("deDonde.aislado.uno", monto, fecha) }
        /// «No cuentan 2 gastos que no se repiten.»
        static func deDondeAislados(_ cuantos: Int) -> String { f("deDonde.aislado.varios", cuantos) }
        /// «En línea recta saldría ~S/ 1,356.00.»
        static func deDondeRecta(_ monto: String) -> String { f("deDonde.recta", monto) }
        /// «Para llegar, unos S/ 16.87 por día de aquí al 31.»
        static func paraLlegar(_ monto: String, ultimoDia: Int) -> String { f("paraLlegar", monto, ultimoDia) }
        /// VoiceOver de la barra: «Llevas S/ 612.40, cierras en ~S/ 1,087.04, planeado S/ 900.00».
        static func barra(gastado: String, cierre: String, planeado: String) -> String {
            f("barra", gastado, cierre, planeado)
        }
        /// El día de la semana en plural, como se dice en «Tus viernes y sábados» (`Calendar` weekday: 1 = domingo).
        static func dia(_ semana: Int) -> String { s("dia.\(min(7, max(1, semana)))") }
    }
}
