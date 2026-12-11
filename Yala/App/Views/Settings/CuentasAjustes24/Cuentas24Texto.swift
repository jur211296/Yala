//
//  Cuentas24Texto.swift
//  Yala
//
//  Los textos de cuentas 2.4 (`cuentas24.*` en `Cuentas24.strings`, los 16 idiomas): la deuda de la tarjeta de crédito,
//  Ajustes › Cuentas, el formulario con vista previa y el widget «Tu gasto del mes». Se leen con el idioma de la app
//  (variante → padre → main → la clave), como `L10n.LimiteTarjeta`.
//

import Foundation

extension L10n {
    enum Cuentas24 {
        static let tabla = "Cuentas24"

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

        private static func s(_ key: String) -> String { string("cuentas24.\(key)") }
        private static func f(_ key: String, _ args: CVarArg...) -> String {
            String(format: s(key), locale: LanguageManager.resolved.locale, arguments: args)
        }

        // MARK: 2 · La tarjeta de crédito dice lo que se debe

        /// «41 % del límite». El porcentaje llega ya formateado.
        static func delLimite(_ porcentaje: String) -> String { f("limite.porcentaje", porcentaje) }

        // MARK: 5 · Ajustes › Cuentas

        /// «5 activas» / «1 activa».
        static func activas(_ n: Int) -> String { n == 1 ? s("lista.activas.una") : f("lista.activas.varias", n) }
        /// «en total»: junto a la suma de las activas en la divisa preferida.
        static var enTotal: String { s("lista.enTotal") }
        /// La fila que abre las archivadas.
        static var archivadas: String { s("lista.archivadas") }
        static var archivadasPie: String { s("archivadas.pie") }
        static var archivadasVacio: String { s("archivadas.vacio") }
        static var seleccionar: String { s("archivadas.seleccionar") }
        static var seleccionarTodo: String { s("archivadas.seleccionarTodo") }
        static var desarchivar: String { s("archivadas.desarchivar") }
        static var deshacer: String { s("archivadas.deshacer") }
        static func seleccionadas(_ n: Int) -> String {
            n == 1 ? s("archivadas.seleccionadas.una") : f("archivadas.seleccionadas.varias", n)
        }
        /// El aviso tras desarchivar: «3 cuentas de vuelta en Activas».
        static func devueltas(_ n: Int) -> String {
            n == 1 ? s("archivadas.devueltas.una") : f("archivadas.devueltas.varias", n)
        }
        /// Con el plan gratis, antes de pasar del límite.
        static func limiteTitulo(_ limite: Int) -> String { f("archivadas.limite.titulo", limite) }
        static func limiteMensaje(_ n: Int) -> String {
            n == 1 ? s("archivadas.limite.mensaje.una") : f("archivadas.limite.mensaje.varias", n)
        }
        static var verPro: String { s("archivadas.limite.verPro") }
        static var ahoraNo: String { s("archivadas.limite.ahoraNo") }

        // MARK: 6 · Formulario

        static var asiSeVera: String { s("formulario.asiSeVera") }
        static var tienesMenos: String { s("formulario.tienesMenos") }
        static var tienesMas: String { s("formulario.tienesMas") }

        // MARK: 3 · Widget «Tu gasto del mes»

        static var gastoTitulo: String { s("gasto.titulo") }
        static var dondeGastas: String { s("gasto.dondeGastas") }
        static var conQueCuenta: String { s("gasto.conQueCuenta") }
        static var esteMes: String { s("gasto.esteMes") }
        /// «4 compras · 12 % del gasto».
        static func compras(_ n: Int, porcentaje: String) -> String {
            n == 1 ? f("gasto.compras.una", porcentaje) : f("gasto.compras.varias", n, porcentaje)
        }
        /// «Y otros 17 comercios · S/ 812.40».
        static func otrosComercios(_ n: Int, monto: String) -> String {
            n == 1 ? f("gasto.otros.uno", monto) : f("gasto.otros.varios", n, monto)
        }
        /// Lo que se registró sin descripción: no tiene comercio.
        static func sinComercio(_ monto: String) -> String { f("gasto.sinComercio", monto) }
        /// «Otras 3» en el reparto por cuenta.
        static func otrasCuentas(_ n: Int) -> String { f("gasto.otrasCuentas", n) }
        static var vacioTitulo: String { s("gasto.vacio.titulo") }
        static var vacioComercios: String { s("gasto.vacio.comercios") }
        static var vacioCuentas: String { s("gasto.vacio.cuentas") }
    }
}
