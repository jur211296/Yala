//
//  EntradaDeConversionSinRecalcularTests.swift
//  YalaTests
//
//  Lote L18, card 6 — ticket `converted-amount-sweep-blind-to-input-changes`.
//
//  `ManualWriteRateQualityTests` vigila a quien escribe el importe convertido. Este barrido vigila la otra mitad: quien
//  cambia una ENTRADA de la conversión de un registro (`amount`, `currencyCode`, `date`) y no lo vuelve a convertir.
//  El importe en la divisa preferida se queda con el valor de antes y sellado como definitivo.
//
//  Mecanismo elegido (de los tres del ticket, con su coste medido el 2026-12-08):
//  - Meter `currency_code` en el grupo `money` de `EntityEmissionMap` toca el canon del canal nube (Merkle, manifest)
//    y solo cazaría lo que además viaja; fuera del toca de este lote.
//  - Encapsular la escritura de las entradas tras un método del modelo obliga a cambiar todos los escritores de
//    `TransactionItem` (también appliers y reconciler, que deben NO recalcular); fuera del toca.
//  - Source-scan por función (este): barrer las funciones de producción que escriben `X.amount|currencyCode|date = …`
//    sobre un registro y no llaman a `recalculatePreferredCurrency(` ni escriben `amountInPreferredCurrency` en el mismo
//    cuerpo. Sin resolver el receptor, el barrido daba 33 funciones (pagos, borradores, grupos, formularios); resuelto
//    por su declaración (`x: TransactionItem`, `let x = … TransactionItem …`, `for x in` sobre algo de esos) o por su
//    nombre (`tx`, `…Tx`, `transaction`, `…Transaction`), da 3. Las exenciones son menos que los hallazgos posibles,
//    que era la condición del ticket para que el detector no se apague solo.
//
//  Lo que deja pasar sin exención, a propósito: los appliers del canal nube (`EntityApplyMap`), el reconciler y el
//  arreglo de signo del chat escriben sus derivadas en el mismo cuerpo o no usan esos receptores; el formulario de
//  registro (`NewTransactionViewModel`) recalcula inline. Si alguno empieza a aparecer, el caso de igualdad lo dirá.
//
//  Mutantes verificados: quitar el filtro de receptor o la comprobación de recálculo tumba el caso de igualdad; los
//  controles positivos (el `bulkUpdateAccount` borrado y el `InitialBalanceService` de antes del arreglo) caen si se
//  rompe la resolución por nombre, y el de `for … in` si se rompe la resolución por declaración.
//

import Foundation
import Testing

@Suite("L18 · Cambiar una entrada de la conversión obliga a reconvertir")
struct EntradaDeConversionSinRecalcularTests {

    /// Las funciones que hoy cambian una entrada sin reconvertir, cada una con su motivo. Igualdad exacta: una
    /// exención que deja de hacer falta también pone el caso en rojo, para que la lista no se pudra.
    static let exenciones: [String: String] = [
        "Yala/Seed/DevSeedFicha.swift::relabelSeedCurrency":
            "semilla DEBUG: cambia la etiqueta de divisa de un corpus sembrado, con las mismas cifras a propósito",
        "Yala/Seed/DevSeedService.swift::relabelPersonalDataToMXN":
            "semilla DEBUG: multiplica importe y convertido por el mismo factor (`*=`), sin pasar por el converter",
    ]

    @Test func lasFuncionesQueNoReconviertenSonLasExentas() throws {
        var encontradas: Set<String> = []
        for (ruta, fuente) in try Self.productionSources() {
            for funcion in Self.funcionesSinReconvertir(en: fuente) {
                encontradas.insert("\(ruta)::\(funcion)")
            }
        }
        let nuevas = encontradas.subtracting(Self.exenciones.keys)
        let muertas = Set(Self.exenciones.keys).subtracting(encontradas)
        #expect(nuevas.isEmpty, "cambian una entrada de la conversión sin reconvertir: \(nuevas.sorted())")
        #expect(muertas.isEmpty, "exenciones que ya no hacen falta (retíralas): \(muertas.sorted())")
    }

    /// Control positivo 1: el `TransactionService.bulkUpdateAccount` borrado el 2026-09-08 (commit `48120f915a`),
    /// tal cual estaba. Era la segunda forma del bug y pasó por delante de `ManualWriteRateQualityTests`.
    @Test func cazaElBulkUpdateAccountBorrado() {
        let fuente = """
            func bulkUpdateAccount(_ transactions: [TransactionItem], account: Account) throws {
                let context = try requireContext()
                for transaction in transactions {
                    transaction.account = account
                    transaction.currencyCode = account.currencyCode
                }
                try context.save()
            }
            """
        #expect(Self.funcionesSinReconvertir(en: fuente) == ["bulkUpdateAccount"])
    }

    /// Control positivo 2: `InitialBalanceService.updateInitialBalanceDateIfNeeded` antes de su arreglo (sin la línea
    /// del recálculo). El receptor sale de un `guard let` sin tipo: lo resuelve el nombre.
    @Test func cazaElSaldoInicialDeAntesDelArreglo() {
        let fuente = """
            static func updateInitialBalanceDateIfNeeded(for account: Account, context: ModelContext) {
                guard let initialBalanceTx = findInitialBalanceTransaction(for: account, in: context) else { return }
                let newDate = calculateInitialBalanceDate(for: account)
                if newDate < initialBalanceTx.date {
                    initialBalanceTx.date = newDate
                }
            }
            """
        #expect(Self.funcionesSinReconvertir(en: fuente) == ["updateInitialBalanceDateIfNeeded"])
    }

    /// Control negativo: el recálculo, la derivada escrita a mano (también con el valor en la línea siguiente, como hace
    /// `NewTransactionViewModel`) y una escritura sobre otro modelo no se cazan.
    @Test func dejaPasarElRecalculoYOtrosModelos() {
        let fuente = """
            func moverFecha(_ tx: TransactionItem, context: ModelContext) {
                tx.date = .now
                tx.recalculatePreferredCurrency(context: context)
            }
            func editarPago(_ payment: ScheduledPayment) {
                payment.amount = 10
                payment.currencyCode = "USD"
            }
            func rehacerFila(context: ModelContext) throws {
                for fila in try context.fetch(FetchDescriptor<TransactionItem>()) {
                    fila.amount = 1
                    fila.amountInPreferredCurrency =
                        1
                }
            }
            """
        #expect(Self.funcionesSinReconvertir(en: fuente).isEmpty)
    }

    /// El receptor resuelto por `for … in` sobre un `fetch` de registros, con un nombre que la pista no reconoce.
    @Test func resuelveElReceptorPorElForIn() {
        let fuente = """
            func reetiquetar(context: ModelContext) throws {
                let filas = try context.fetch(FetchDescriptor<TransactionItem>())
                for fila in filas {
                    fila.currencyCode = "PEN"
                }
            }
            """
        #expect(Self.funcionesSinReconvertir(en: fuente) == ["reetiquetar"])
    }

    // MARK: - El barrido

    private static let escritura = #/\b([A-Za-z_][A-Za-z0-9_]*)\.(amount|currencyCode|date)\s*=(?!=)/#
    /// `recalcular(` es el cierre obligatorio con el que quien llama dice cómo se reconvierte (YAL-102: el import, fuera del
    /// hilo principal, lo apunta para convertirlo todo junto; los demás pasan `recalculatePreferredCurrency`).
    private static let reconversion = #/recalculatePreferredCurrency\(|\brecalcular\(|amountInPreferredCurrency\s*=(?!=)/#
    private static let pistaDeNombre = #/^(tx|[a-z][A-Za-z0-9]*Tx|transaction|[a-z][A-Za-z0-9]*Transaction)$/#
    private static let declaracionTipada = #/\b([a-z][A-Za-z0-9_]*)\s*:\s*\[?TransactionItem\b/#
    private static let declaracionAsignada = #/\b(?:let|var)\s+([a-z][A-Za-z0-9_]*)\s*(?::[^=]*)?=\s*(.*)/#
    private static let bucle = #/\bfor\s+([a-z][A-Za-z0-9_]*)\s+in\s+(.*)/#
    private static let cabecera = #/\bfunc ([A-Za-z0-9_]+)/#
    private static let primerIdentificador = #/^\s*(?:try\s+)?([A-Za-z_][A-Za-z0-9_]*)/#

    /// Nombres de las funciones de `fuente` que escriben una entrada de la conversión sobre un registro y no reconvierten.
    static func funcionesSinReconvertir(en fuente: String) -> [String] {
        let lineas = fuente.split(separator: "\n", omittingEmptySubsequences: false).map { linea -> String in
            guard let comentario = linea.range(of: "//") else { return String(linea) }
            return String(linea[..<comentario.lowerBound])
        }
        var resultado: [String] = []
        var i = 0
        while i < lineas.count {
            guard let cab = lineas[i].firstMatch(of: cabecera) else {
                i += 1
                continue
            }
            let nombre = cab.output.1
            var profundidad = 0
            var empezo = false
            var j = i
            while j < lineas.count {
                profundidad += lineas[j].filter { $0 == "{" }.count - lineas[j].filter { $0 == "}" }.count
                if lineas[j].contains("{") { empezo = true }
                if empezo && profundidad <= 0 { break }
                j += 1
            }
            let fin = min(j, lineas.count - 1)
            let cuerpo = lineas[i...fin]
            let registros = receptoresDeRegistro(cuerpo)
            let escribe = cuerpo.contains { linea in
                linea.matches(of: escritura).contains { m in
                    let receptor = String(m.output.1)
                    guard receptor != "self" else { return false }
                    return registros.contains(receptor) || receptor.wholeMatch(of: pistaDeNombre) != nil
                }
            }
            if escribe && !cuerpo.contains(where: { $0.contains(reconversion) }) {
                resultado.append(String(nombre))
            }
            i = empezo ? fin + 1 : i + 1
        }
        return resultado
    }

    /// Variables del cuerpo cuyo tipo es (o recorre) `TransactionItem`, en orden de aparición.
    private static func receptoresDeRegistro(_ cuerpo: ArraySlice<String>) -> Set<String> {
        var nombres: Set<String> = []
        for linea in cuerpo {
            for m in linea.matches(of: declaracionTipada) {
                nombres.insert(String(m.output.1))
            }
            for patron in [declaracionAsignada, bucle] {
                guard let m = linea.firstMatch(of: patron) else { continue }
                let n = m.output.1
                let expr = m.output.2
                let cabeza = expr.firstMatch(of: primerIdentificador).map { String($0.output.1) }
                if expr.contains("TransactionItem") || cabeza.map(nombres.contains) == true {
                    nombres.insert(String(n))
                }
            }
        }
        return nombres
    }

    /// Fuentes de los tres árboles de producción, con su ruta relativa al repo.
    private static func productionSources() throws -> [(String, String)] {
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        var fuentes: [(String, String)] = []
        for arbol in ["Yala", "YalaWidgets", "YalaShare"] {
            let base = raiz.appendingPathComponent(arbol)
            guard let enumerador = FileManager.default.enumerator(at: base, includingPropertiesForKeys: nil) else {
                continue
            }
            for case let url as URL in enumerador where url.pathExtension == "swift" {
                let relativa = String(url.path.dropFirst(raiz.path.count + 1))
                fuentes.append((relativa, try String(contentsOf: url, encoding: .utf8)))
            }
        }
        #expect(fuentes.count > 500, "el barrido tiene que ver los tres árboles (vio \(fuentes.count) ficheros)")
        return fuentes
    }
}
