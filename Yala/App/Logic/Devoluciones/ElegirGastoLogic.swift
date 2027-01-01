//
//  ElegirGastoLogic.swift
//  Yala
//
//  El buscador «Elige el gasto» (devoluciones, propuesta E, piezas 4 y 5): qué gastos se ofrecen, cómo se buscan y se filtran,
//  cuáles se sugieren y cómo se agrupan por mes y día. Trabaja sobre copias sueltas (`Candidato`), sin SwiftData, para buscar en
//  todo el historial fuera del hilo principal. No guarda nada.
//
//  La regla de texto y monto es la de Buscar (`RecordsListSearchLogic`), aplicada palabra por palabra: «delivery visa»
//  encuentra el delivery que se pagó con la Visa.
//

import Foundation
import SwiftData

nonisolated enum ElegirGastoLogic {

    // MARK: - Qué se ofrece

    /// Lo que decide si un registro puede recibir una devolución.
    struct Rasgos: Equatable {
        var importe: Double
        var esIngreso: Bool
        var tipoDeAjuste: String?
        var parDeTransferencia: String?
        var gastoDeGrupo: String?
        var zonaDeGrupo: String?
        var pagoDeGrupo: String?
        var esCuentaDeSistema = false
    }

    /// Solo gastos corrientes. Fuera: ingresos, devoluciones (positivas), transferencias, ajustes de saldo y todo lo de
    /// grupo, que incluye los préstamos con una persona (son pagos de grupo).
    static func seOfrece(_ r: Rasgos) -> Bool {
        r.importe.isFinite && r.importe < 0 && !r.esIngreso
            && r.tipoDeAjuste == nil && r.parDeTransferencia == nil
            && r.gastoDeGrupo == nil && r.zonaDeGrupo == nil && r.pagoDeGrupo == nil
            && !r.esCuentaDeSistema
    }

    // MARK: - La copia que se busca

    struct Candidato: Identifiable, Equatable, Sendable {
        let id: PersistentIdentifier
        let fecha: Date
        let creado: Date
        /// En positivo, en la moneda del registro.
        let importe: Double
        let divisa: String
        /// En positivo, en la moneda principal; `nil` si falta y el gasto no es reciente.
        let importeEnPreferida: Double?
        var nota: String?
        var categoria: String?
        var subcategoria: String?
        var cuenta: String?
        var necesidad: String?
        var etiquetas: [String] = []
        // Lo que miran los filtros: por identificador, para no confundir dos cuentas con el mismo nombre.
        /// La cuenta; en una tarjeta con varias monedas, la principal, así «Visa» trae también sus gastos en dólares.
        var cuentaID: PersistentIdentifier?
        var categoriaID: PersistentIdentifier?
        var subcategoriaID: PersistentIdentifier?
        var necesidadValor: SubcategoryNeed = .unclassified
        var etiquetaIDs: Set<UUID> = []
    }

    // MARK: - Lo que se pide

    /// Los filtros del buscador. Son suyos: nacen vacíos al abrirlo y se van al cerrarlo; no tocan los de la sesión
    /// (Registros, Panel y Estadísticas). Se suman entre sí y con el texto.
    struct Filtros: Equatable, Sendable {
        var periodo: PeriodoElegirGastoLogic.Periodo = .todo
        var cuentas: Set<PersistentIdentifier> = []
        /// Cada categoría elegida con sus subcategorías. Sin ninguna es la categoría entera, también lo que no tiene
        /// subcategoría.
        var categorias: [PersistentIdentifier: Set<PersistentIdentifier>] = [:]
        var necesidades: Set<SubcategoryNeed> = []
        var etiquetas: Set<UUID> = []
        var divisa: String?
        var monto = Monto()
        /// La moneda del monto cuando no se eligió una: la del ingreso. No es un filtro.
        var divisaBase = ""

        var divisaDelMonto: String { divisa ?? divisaBase }

        var activos: Int {
            [periodo.estaActivo, !cuentas.isEmpty, !categorias.isEmpty, !necesidades.isEmpty, !etiquetas.isEmpty,
             divisa != nil, monto.tope != nil].filter { $0 }.count
        }

        mutating func limpiar() { self = Filtros(divisaBase: divisaBase) }

        /// La regla completa, con el período ya resuelto para no recalcular las fechas en cada gasto.
        func admite(_ gasto: Candidato, tramo: PeriodoElegirGastoLogic.Tramo) -> Bool {
            guard tramo.contiene(gasto.fecha) else { return false }
            if !cuentas.isEmpty {
                guard let cuenta = gasto.cuentaID, cuentas.contains(cuenta) else { return false }
            }
            if !categorias.isEmpty {
                guard let categoria = gasto.categoriaID, let elegidas = categorias[categoria] else { return false }
                if !elegidas.isEmpty {
                    guard let subcategoria = gasto.subcategoriaID, elegidas.contains(subcategoria) else { return false }
                }
            }
            if !necesidades.isEmpty && !necesidades.contains(gasto.necesidadValor) { return false }
            if !etiquetas.isEmpty && etiquetas.isDisjoint(with: gasto.etiquetaIDs) { return false }
            if let divisa, gasto.divisa != divisa { return false }
            if let tope = monto.tope {
                // El monto se compara en la moneda del registro, como en toda la app: 100 soles no son 100 dólares.
                return gasto.divisa == divisaDelMonto && tope.contiene(gasto.importe)
            }
            return true
        }

        mutating func alternarCategoria(_ id: PersistentIdentifier) {
            categorias[id] = categorias[id] == nil ? [] : nil
        }

        /// Con la categoría entera, tocar una subcategoría deja solo esa. Al quitar la última, vuelve a ser entera.
        mutating func alternarSubcategoria(_ id: PersistentIdentifier, de categoria: PersistentIdentifier) {
            categorias[categoria, default: []].formSymmetricDifference([id])
        }
    }

    /// El filtro de monto. Guarda lo escrito para que el campo no lo pierda al cerrar y volver a abrir la hoja.
    struct Monto: Equatable, Sendable {
        enum Tipo: CaseIterable, Sendable { case cualquiera, cerca, mayor, menor, entre }

        /// Sin signo y con los dos extremos incluidos.
        struct Tope: Equatable, Sendable {
            var minimo: Double?
            var maximo: Double?

            /// Medio céntimo de holgura: el importe es `Double`.
            func contiene(_ importe: Double) -> Bool {
                (minimo.map { importe > $0 - 0.005 } ?? true) && (maximo.map { importe < $0 + 0.005 } ?? true)
            }
        }

        var tipo: Tipo = .cualquiera
        var textoA = ""
        var textoB = ""
        private(set) var a: Double?
        private(set) var b: Double?

        /// Lee lo escrito con el separador de la región. Un campo vacío o ilegible no vale 0: no filtra.
        @MainActor mutating func leer(locale: Locale = .current) {
            a = Self.numero(textoA, locale)
            b = Self.numero(textoB, locale)
        }

        @MainActor private static func numero(_ texto: String, _ locale: Locale) -> Double? {
            let limpio = sinMiles(texto, separador: locale.decimalSeparator ?? ".")
            guard limpio.filter({ !$0.isNumber }).count <= 1,
                limpio.allSatisfy({ $0.isNumber || $0 == "." || $0 == "," }) else { return nil }
            guard let valor = AmountFilterTextLogic.amount(from: limpio, locale: locale) else { return nil }
            let numero = NSDecimalNumber(decimal: valor).doubleValue
            return numero.isFinite && numero >= 0 ? numero : nil
        }

        /// «1,000» con punto decimal son mil: `Decimal(string:)` se quedaba en el 1. Un «12,5» suelto sí son doce y medio.
        private static func sinMiles(_ texto: String, separador: String) -> String {
            let miles = separador == "." ? "," : "."
            let limpio = texto.filter { !$0.isWhitespace }
            let grupos = limpio.components(separatedBy: separador)[0].components(separatedBy: miles)
            let sonMiles = grupos.count > 1 && grupos.dropFirst().allSatisfy { $0.count == 3 }
            return sonMiles
                ? limpio.replacingOccurrences(of: miles, with: "") : limpio.replacingOccurrences(of: miles, with: separador)
        }

        /// «Cerca de» es un 10 % por cada lado.
        static let margen = 0.1

        /// `nil`: no filtra, porque no se eligió ninguno o falta el monto.
        var tope: Tope? {
            func centimos(_ valor: Double) -> Double { (valor * 100).rounded() / 100 }
            switch tipo {
            case .cualquiera:
                return nil
            case .cerca:
                guard let a, a > 0 else { return nil }
                return Tope(minimo: centimos(a * (1 - Self.margen)), maximo: centimos(a * (1 + Self.margen)))
            case .mayor:
                return a.map { Tope(minimo: $0 + 0.01) }
            case .menor:
                guard let a, a > 0 else { return nil }
                return Tope(maximo: a - 0.01)
            case .entre:
                guard a != nil || b != nil else { return nil }
                if let a, let b, a > b { return Tope(minimo: b, maximo: a) }
                return Tope(minimo: a, maximo: b)
            }
        }
    }

    struct Criterio: Equatable, Sendable {
        var texto = ""
        var filtros = Filtros()

        var textoLimpio: String { texto.trimmingCharacters(in: .whitespacesAndNewlines) }
        /// Sin texto ni filtros: se ven las sugerencias y todo el historial.
        var estaVacio: Bool { textoLimpio.isEmpty && filtros.activos == 0 }
    }

    /// El ingreso para el que se busca: su monto decide las sugerencias.
    struct Referencia: Equatable, Sendable {
        let importe: Double
        let divisa: String
        var importeEnPreferida: Double?
    }

    // MARK: - Buscar

    /// Los gastos que cumplen, del más reciente al más antiguo.
    static func buscar(
        _ gastos: [Candidato], _ criterio: Criterio, ahora: Date = .now, calendar: Calendar = .current
    ) -> [Candidato] {
        let tramo = PeriodoElegirGastoLogic.tramo(criterio.filtros.periodo, ahora: ahora, calendar: calendar)
        let texto = criterio.textoLimpio
        let entero = RecordsListSearchLogic.query(texto)
        let partes = palabras(texto).map(RecordsListSearchLogic.query)
        return gastos.filter { gasto in
            guard criterio.filtros.admite(gasto, tramo: tramo) else { return false }
            guard !texto.isEmpty else { return true }
            let campos = campos(gasto)
            if RecordsListSearchLogic.matches(campos, query: entero) { return true }
            return partes.count > 1 && partes.allSatisfy { RecordsListSearchLogic.matches(campos, query: $0) }
        }
        .sorted(by: masRecientePrimero)
    }

    /// Las palabras que se exigen. Un símbolo de moneda suelto («S/» en «delivery S/ 100») no es una palabra.
    static func palabras(_ texto: String) -> [String] {
        let monedas: Set<Character> = ["$", "/", "€", "£", "¥", "₩", "₹", "₱"]
        return texto.split(whereSeparator: \.isWhitespace).map(String.init).filter { palabra in
            palabra.contains(where: \.isNumber) || palabra.count > 3 || !palabra.contains(where: monedas.contains)
        }
    }

    private static func campos(_ gasto: Candidato) -> RecordsListSearchLogic.Fields {
        RecordsListSearchLogic.Fields(
            note: gasto.nota, category: gasto.categoria, subcategory: gasto.subcategoria, account: gasto.cuenta,
            need: gasto.necesidad, tags: gasto.etiquetas, signedAmount: gasto.importe)
    }

    private static func masRecientePrimero(_ a: Candidato, _ b: Candidato) -> Bool {
        a.fecha != b.fecha ? a.fecha > b.fecha : a.creado > b.creado
    }

    // MARK: - Sugerir

    static let maximoDeSugerencias = 3
    static let diasRecientes = 30

    /// Hasta 3 gastos de los últimos 30 días de ese monto o más, del más reciente al más antiguo. Son una ayuda: ninguno
    /// queda elegido. Sin monto no hay sugerencias.
    static func sugerencias(
        _ gastos: [Candidato], para referencia: Referencia?, ahora: Date = .now, calendar: Calendar = .current
    ) -> [Candidato] {
        guard let referencia, referencia.importe.isFinite, referencia.importe > 0 else { return [] }
        let hoy = calendar.startOfDay(for: ahora)
        guard let desde = calendar.date(byAdding: .day, value: -(diasRecientes - 1), to: hoy),
              let manana = calendar.date(byAdding: .day, value: 1, to: hoy) else { return [] }
        let recientes = gastos.filter { $0.fecha >= desde && $0.fecha < manana && alcanza($0, referencia) }
        return Array(recientes.sorted(by: masRecientePrimero).prefix(maximoDeSugerencias))
    }

    /// En la misma moneda, importe contra importe; en otra, los dos en la moneda principal. Medio céntimo de holgura.
    private static func alcanza(_ gasto: Candidato, _ referencia: Referencia) -> Bool {
        let holgura = 0.005
        if gasto.divisa == referencia.divisa { return gasto.importe >= referencia.importe - holgura }
        guard let gastado = gasto.importeEnPreferida, let pedido = referencia.importeEnPreferida else { return false }
        return gastado >= pedido - holgura
    }

    // MARK: - Por mes y día, por tramos

    struct Dia: Identifiable, Equatable, Sendable {
        let fecha: Date
        let gastos: [Candidato]
        var id: Date { fecha }
    }

    struct Mes: Identifiable, Equatable, Sendable {
        let inicio: Date
        /// Los gastos del mes en todo el resultado, aunque todavía no se haya bajado hasta ellos.
        let total: Int
        let dias: [Dia]
        var id: Date { inicio }
    }

    /// Cuántos gastos más se pintan cada vez que se llega al final.
    static let tramo = 60

    /// Los primeros `limite` gastos, por mes y día. `gastos` llega ya ordenado.
    static func meses(_ gastos: [Candidato], limite: Int, calendar: Calendar = .current) -> [Mes] {
        func mes(_ fecha: Date) -> Date {
            calendar.dateInterval(of: .month, for: fecha)?.start ?? calendar.startOfDay(for: fecha)
        }
        var totales: [Date: Int] = [:]
        for gasto in gastos { totales[mes(gasto.fecha), default: 0] += 1 }
        let porDia = Dictionary(grouping: gastos.prefix(limite)) { calendar.startOfDay(for: $0.fecha) }
        let porMes = Dictionary(grouping: porDia.map { Dia(fecha: $0.key, gastos: $0.value) }) { mes($0.fecha) }
        return porMes
            .map { Mes(inicio: $0.key, total: totales[$0.key] ?? 0, dias: $0.value.sorted { $0.fecha > $1.fecha }) }
            .sorted { $0.inicio > $1.inicio }
    }

    // MARK: - Todo junto

    struct Resultado: Equatable, Sendable {
        /// El criterio con el que se calculó: la pantalla pinta los títulos de este, no del que se está escribiendo.
        let criterio: Criterio
        let gastos: [Candidato]
        let sugerencias: [Candidato]
    }

    static func resultado(
        _ gastos: [Candidato], criterio: Criterio, referencia: Referencia?, ahora: Date = .now,
        calendar: Calendar = .current
    ) -> Resultado {
        Resultado(
            criterio: criterio,
            gastos: buscar(gastos, criterio, ahora: ahora, calendar: calendar),
            sugerencias: criterio.estaVacio
                ? sugerencias(gastos, para: referencia, ahora: ahora, calendar: calendar) : [])
    }
}

// MARK: - Desde SwiftData

extension ElegirGastoLogic {

    /// Los gastos que se ofrecen, del más reciente al más antiguo. Un fallo al leer se lanza: no es «no hay gastos».
    @MainActor
    static func leer(_ context: ModelContext) throws -> [TransactionItem] {
        let descriptor = FetchDescriptor<TransactionItem>(
            predicate: #Predicate { $0.amount < 0 && $0.balanceAdjustmentType == nil && $0.transferPairID == nil },
            sortBy: [SortDescriptor(\.date, order: .reverse), SortDescriptor(\.createdAt, order: .reverse)])
        let gastos = RecordPendingDeletion.shared.visible(try context.fetch(descriptor)).filter { seOfrece(rasgos($0)) }
        // Un préstamo aprobado en la Bandeja no lleva marca de grupo en el registro: se reconoce por su pago. Es la misma
        // regla con la que `DevolucionesService` rechaza la unión.
        let dePrestamo = PrestamosEnEstadisticas.filas(de: gastos, context: context)
        return dePrestamo.isEmpty ? gastos : gastos.filter { !dePrestamo.contains($0.persistentModelID) }
    }

    @MainActor
    static func rasgos(_ tx: TransactionItem) -> Rasgos {
        Rasgos(
            importe: tx.amount, esIngreso: TransactionClassificationLogic.isIncome(tx),
            tipoDeAjuste: tx.balanceAdjustmentType, parDeTransferencia: tx.transferPairID,
            gastoDeGrupo: tx.splitExpenseID, zonaDeGrupo: tx.splitGroupZoneID, pagoDeGrupo: tx.splitSettlementID,
            esCuentaDeSistema: tx.account?.isSystemAccount == true)
    }

    @MainActor
    static func candidato(
        _ tx: TransactionItem, preferida: String, etiquetas: [String], etiquetaIDs: Set<UUID> = [],
        cuenta: Account? = nil, converter: CurrencyConverting, ahora: Date = .now
    ) -> Candidato {
        let sinNecesidad = tx.subcategory == nil && tx.needOverride == nil
        return Candidato(
            id: tx.persistentModelID, fecha: tx.date, creado: tx.createdAt, importe: abs(tx.amount),
            divisa: tx.currencyCode,
            importeEnPreferida: enPreferida(tx, preferida: preferida, converter: converter, ahora: ahora),
            nota: tx.note, categoria: tx.category?.name, subcategoria: tx.subcategory?.name, cuenta: tx.account?.name,
            necesidad: sinNecesidad ? nil : tx.effectiveNeed.displayName, etiquetas: etiquetas,
            cuentaID: (cuenta ?? tx.account)?.persistentModelID,
            categoriaID: (tx.category ?? tx.subcategory?.category)?.persistentModelID,
            subcategoriaID: tx.subcategory?.persistentModelID, necesidadValor: tx.effectiveNeed,
            etiquetaIDs: etiquetaIDs)
    }

    /// El importe en la moneda principal. Si el guardado falta o es de otra moneda principal, se reconvierte, pero solo
    /// en lo reciente: las sugerencias son las únicas que lo leen, y así no se consultan tasas de todo el historial.
    @MainActor
    private static func enPreferida(
        _ tx: TransactionItem, preferida: String, converter: CurrencyConverting, ahora: Date
    ) -> Double? {
        let seLee = CashFlowCalculator.readsStoredAmount(tx, currencyCode: preferida, adjustment: .none)
        let margen = TimeInterval((diasRecientes + 1) * 86_400)
        guard seLee || tx.date >= ahora.addingTimeInterval(-margen) else { return nil }
        return abs(CashFlowCalculator.resolvedAmount(
            tx, currencyCode: preferida, adjustment: .none, converter: converter).value)
    }

    // MARK: - Qué se puede filtrar

    /// Una opción de un filtro: lo que se pinta y su identificador.
    struct Opcion<ID: Hashable>: Identifiable {
        let id: ID
        let nombre: String
        let color: String
    }

    struct OpcionDeCategoria: Identifiable {
        let id: PersistentIdentifier
        let nombre: String
        let color: String
        let subcategorias: [Opcion<PersistentIdentifier>]
    }

    /// Solo lo que tiene algún gasto que elegir: una opción nunca lleva a una lista vacía por sí sola, y una cuenta
    /// archivada o una categoría oculta con gastos viejos sí sale.
    struct Opciones {
        var cuentas: [Opcion<PersistentIdentifier>] = []
        var categorias: [OpcionDeCategoria] = []
        var etiquetas: [Opcion<UUID>] = []
        var divisas: [String] = []
        var meses: [PeriodoElegirGastoLogic.Mes] = []
    }

    /// La cuenta con la que se filtra cada cuenta: la línea de una tarjeta, su principal; las demás, ellas mismas.
    @MainActor
    static func principales(_ cuentas: [Account]) -> [PersistentIdentifier: Account] {
        let roles = AccountLineLogic.resolve(cuentas.map { AccountLineNode($0) })
        let porID = Dictionary(cuentas.map { ($0.shortcutID, $0) }, uniquingKeysWith: { primera, _ in primera })
        return Dictionary(uniqueKeysWithValues: cuentas.map { cuenta in
            if case .line(let principal)? = roles[cuenta.shortcutID], let tarjeta = porID[principal] {
                return (cuenta.persistentModelID, tarjeta)
            }
            return (cuenta.persistentModelID, cuenta)
        })
    }

    @MainActor
    static func opciones(
        _ gastos: [TransactionItem], candidatos: [Candidato], principales: [PersistentIdentifier: Account],
        etiquetas: [UUID: Tag], ahora: Date = .now, calendar: Calendar = .current
    ) -> Opciones {
        var cuentas: [PersistentIdentifier: Account] = [:]
        var categorias: [PersistentIdentifier: Category] = [:]
        var subcategorias: [PersistentIdentifier: [PersistentIdentifier: Subcategory]] = [:]
        for gasto in gastos where !gasto.isDeleted && gasto.modelContext != nil {
            if let cuenta = gasto.account {
                let principal = principales[cuenta.persistentModelID] ?? cuenta
                cuentas[principal.persistentModelID] = principal
            }
            guard let categoria = gasto.category ?? gasto.subcategory?.category else { continue }
            categorias[categoria.persistentModelID] = categoria
            if let subcategoria = gasto.subcategory {
                subcategorias[categoria.persistentModelID, default: [:]][subcategoria.persistentModelID] = subcategoria
            }
        }
        func porNombre(_ a: String, _ b: String) -> Bool { a.localizedStandardCompare(b) == .orderedAscending }
        let usadas = candidatos.reduce(into: Set<UUID>()) { $0.formUnion($1.etiquetaIDs) }
        return Opciones(
            cuentas: cuentas.values.sorted { porNombre($0.name, $1.name) }
                .map { Opcion(id: $0.persistentModelID, nombre: $0.name, color: $0.colorHex) },
            categorias: categorias.values
                .sorted { $0.sortOrder != $1.sortOrder ? $0.sortOrder < $1.sortOrder : porNombre($0.name, $1.name) }
                .map { categoria in
                    OpcionDeCategoria(
                        id: categoria.persistentModelID, nombre: categoria.name, color: categoria.colorHex,
                        subcategorias: (subcategorias[categoria.persistentModelID] ?? [:]).values
                            .sorted {
                                $0.sortOrder != $1.sortOrder ? $0.sortOrder < $1.sortOrder : porNombre($0.name, $1.name)
                            }
                            .map {
                                Opcion(id: $0.persistentModelID, nombre: $0.name, color: $0.colorHex ?? categoria.colorHex)
                            })
                },
            etiquetas: usadas.compactMap { etiquetas[$0] }.sorted { porNombre($0.name, $1.name) }
                .map { Opcion(id: $0.id, nombre: $0.name, color: $0.colorHex) },
            divisas: Set(candidatos.map(\.divisa)).sorted(),
            meses: PeriodoElegirGastoLogic.meses(de: candidatos.map(\.fecha), ahora: ahora, calendar: calendar))
    }

    /// La moneda del filtro de monto: la del ingreso si hay gastos en ella; si no, la principal o la que haya.
    static func divisaBase(ingreso: String, preferida: String, disponibles: [String]) -> String {
        [ingreso, preferida].first(where: disponibles.contains) ?? disponibles.first ?? ingreso
    }
}
