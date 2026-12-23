//
//  ConciliadorModelo.swift
//  Yala
//
//  El flujo del conciliador de una cuenta: elegir el mes, leer el estado de cuenta (`EstadoDeCuentaLector`, la misma
//  lectura de «Empieza con tu último mes»), comparar (`ConciliadorMotor`) y guardar lo que la persona decide. Lo guarda
//  quien presenta la hoja (`AccountDetailSheet`): la lectura cuesta IA y no puede perderse si SwiftUI recrea la vista.
//
//  Al guardar:
//  - lo que falta y está marcado se registra en la cuenta («Registrar») o queda en la Bandeja con origen
//    «Estado de cuenta» («A la Bandeja»); lo no marcado no se guarda;
//  - «Usar el del banco» cambia el monto del registro de Yala;
//  - lo que está solo en Yala y la persona mueve, pasa a la otra cuenta;
//  - las parejas con otro nombre enseñan a Yala el nombre del banco (`MerchantMemoryService`, sin aporte a «Comercios en
//    común»).
//
//  En una tarjeta de crédito (card YAL-565) el conciliador trabaja con su grupo de líneas (la principal y sus líneas en
//  otra divisa): las filas leídas se reparten por moneda (`ConciliadorTarjeta`), cada línea tiene su resultado y su saldo,
//  y cada fila se guarda en su línea. `resultado` es el de la principal; `resultados`, todos. Una cuenta normal es un
//  grupo de una línea y se comporta como siempre.
//

import Foundation
import SwiftData
import UIKit

@MainActor
@Observable
final class ConciliadorModelo: Identifiable {

    enum Fase: Equatable {
        case ajustes
        case leyendo
        case resultado
        case listo
    }

    /// Lo que se hizo al cerrar, para «Listo».
    struct Resumen: Equatable {
        let registrados: Int
        let aBandeja: Int
        let montosCambiados: Int
        let movidos: Int
        let saldoFinal: Double
        let saldoBanco: Double
        let destino: ConciliadorLogica.Destino
        let fueRegalo: Bool
        var ajustado = false
        /// Una entrada por línea de la tarjeta, la principal primero (una sola en una cuenta normal).
        var lineas: [ResumenLinea] = []

        var cuadra: Bool { ajustado || ConciliadorMotor.cuadra(saldoFinal, saldoBanco) }
        var ofreceAjuste: Bool {
            !ajustado && ConciliadorLogica.ofreceAjuste(saldoFinal: saldoFinal, saldoBanco: saldoBanco, destino: destino)
        }
    }

    /// El cierre de una línea: su saldo y si se ajustó.
    struct ResumenLinea: Equatable {
        let lineaID: UUID
        let moneda: String
        let saldoFinal: Double
        let saldoBanco: Double
        var ajustado = false

        var cuadra: Bool { ajustado || ConciliadorMotor.cuadra(saldoFinal, saldoBanco) }
        func ofreceAjuste(destino: ConciliadorLogica.Destino) -> Bool {
            !ajustado && ConciliadorLogica.ofreceAjuste(saldoFinal: saldoFinal, saldoBanco: saldoBanco, destino: destino)
        }
    }

    let id = UUID()
    let cuenta: Account
    var mes: DateInterval
    let acceso: ConciliadorLogica.Acceso

    private(set) var fase: Fase = .ajustes
    /// El paso de «Comparando»: 0 leer, 1 leído, 2 comparar, 3 otro nombre, 4 hecho.
    private(set) var paso = 0
    private(set) var paginaEnCurso: Int?
    /// El resultado de la principal (el de la cuenta, en una cuenta normal).
    var resultado: ConciliadorMotor.Resultado? { resultados.first?.resultado }
    /// Un resultado por línea de la tarjeta, la principal primero.
    private(set) var resultados: [ConciliadorTarjeta.ResultadoLinea] = []
    /// Las cuentas de cada línea, en el orden de `resultados`.
    private(set) var lineas: [Account] = []
    private(set) var pantalla: ConciliadorLogica.Pantalla?
    private(set) var resumen: Resumen?

    /// Lo que falta, marcado para guardar (por id de la fila del banco). Los ids son únicos entre líneas.
    var marcadas: Set<Int> = []
    /// Cuotas ya registradas que la persona marca igual: salen desmarcadas.
    var cuotasMarcadas: Set<Int> = []
    /// Montos distintos en los que se usa el del banco.
    var corregidos: Set<Int> = []
    /// Registros solo en Yala que se mueven a otra cuenta.
    var movidos: [String: Account] = [:]
    var verCoinciden = false

    let lector: EstadoDeCuentaLector
    @ObservationIgnored private(set) var borradores: [Int: InboxDraft] = [:]
    @ObservationIgnored private var registros: [String: TransactionItem] = [:]
    /// En qué línea va cada fila del banco (por su id), para guardarla ahí.
    @ObservationIgnored private var lineaDeLaFila: [Int: Account] = [:]
    @ObservationIgnored private var seguirConLoLeido = false
    @ObservationIgnored private var verLaLista = false
    @ObservationIgnored private var aceptaLaCuenta = false
    @ObservationIgnored private let calendar: Calendar

    init(cuenta: Account, mes: DateInterval, acceso: ConciliadorLogica.Acceso,
         lectura: @escaping EstadoDeCuentaLector.Lectura, calendar: Calendar = .current) {
        self.cuenta = cuenta
        self.mes = mes
        self.acceso = acceso
        self.lector = EstadoDeCuentaLector(leer: lectura)
        self.calendar = calendar
    }

    var monedaCuenta: String { lineas.first?.currencyCode ?? cuenta.currencyCode }

    // MARK: - Abrir y leer

    func abrirPDF(_ datos: Data, clave: String? = nil) -> EstadoDeCuentaLector.Apertura {
        lector.abrir(datos, clave: clave)
    }

    func abrirImagenes(_ datos: [Data]) -> EstadoDeCuentaLector.Apertura {
        lector.abrirImagenes(datos)
    }

    /// Lee todo (o solo las páginas que fallaron) y compara.
    func leer(paginas: [Int]? = nil, context: ModelContext) async {
        fase = .leyendo
        paso = 0
        // P2: sin Pro, la primera va de regalo con el cupo de prueba de la foto, como «Empieza con tu último mes».
        let usaRegalo = acceso == .regalo
        if usaRegalo { FeatureGateService.shared.enableSetupTrial(for: .imageInput) }
        await lector.leer(paginas: paginas) { [weak self] numero in self?.paginaEnCurso = numero }
        if usaRegalo {
            FeatureGateService.shared.disableSetupTrial(for: .imageInput)
            if ConciliadorLogica.gastaElRegalo(lector.desenlace) {
                UserDefaults.standard.set(true, forKey: ConciliadorLogica.Clave.regaloUsado)
            }
        }
        paginaEnCurso = nil
        // Los tres últimos pasos duran lo justo para verse, solo con la Gota en pantalla y sin errores (card YAL-725).
        let espera = ConciliadorEspera.shared.pasos(de: id, desenlace: lector.desenlace)
        paso = 1
        await espera.completar()
        paso = 2
        comparar(context: context)
        await espera.completar()
        paso = 3
        await espera.completar()
        paso = 4
        await espera.gestoFinal()
        fase = .resultado
    }

    /// «Seguir con lo leído» tras una página que falló.
    func seguirSinLasFallidas() {
        seguirConLoLeido = true
        recalcularPantalla()
    }

    /// «Elegir categorías» en «vacío»: abre la lista, donde se elige la categoría de cada fila.
    func elegirCategorias() {
        verLaLista = true
        recalcularPantalla()
    }

    /// «Es esta cuenta, seguir»: lo leído se toma en la moneda de la cuenta.
    func aceptarEstaCuenta(context: ModelContext) {
        aceptaLaCuenta = true
        comparar(context: context)
    }

    /// «Cambiar el archivo»: vuelve al principio con el mismo mes.
    func volverAEmpezar() {
        descartarBorradores()
        resultados = []
        pantalla = nil
        seguirConLoLeido = false
        aceptaLaCuenta = false
        verLaLista = false
        fase = .ajustes
    }

    // MARK: - Comparar

    func comparar(context: ModelContext) {
        let filas = filasDelBanco(context: context)
        lineas = Self.lineas(de: cuenta, context: context)
        let principal = lineas.first ?? cuenta
        registros = [:]
        let entradas = lineas.enumerated().map { indice, linea in
            registrosDeYala(de: linea, prefijo: "l\(indice)-", context: context)
        }
        let pago = ConciliadorTarjeta.pagoDelPeriodo(mes, statementDay: principal.creditCardStatementDay,
                                                      paymentDay: principal.creditCardPaymentDay, calendar: calendar)
        resultados = ConciliadorTarjeta.conciliar(banco: filas, entradas: entradas, periodo: mes, pagoDelPeriodo: pago,
                                                  calendar: calendar)
        lineaDeLaFila = [:]
        for (linea, r) in zip(lineas, resultados.map(\.resultado)) {
            let ids = r.faltan.map(\.id) + r.cuotasRegistradas.map(\.banco.id)
            for id in ids { lineaDeLaFila[id] = linea }
        }
        marcadas = Set(resultados.flatMap { $0.resultado.faltan.map(\.id) })
        cuotasMarcadas = []
        corregidos = Set(resultados.flatMap { $0.resultado.montoDistinto.map(\.banco.id) })
        movidos = [:]
        recalcularPantalla()
    }

    private func recalcularPantalla() {
        pantalla = ConciliadorLogica.pantalla(
            desenlace: lector.desenlace, monedaDocumento: lector.monedaDelDocumento,
            monedasCuenta: lineas.isEmpty ? [cuenta.currencyCode] : lineas.map(\.currencyCode),
            resultados: resultados.map(\.resultado), seguirConLoLeido: seguirConLoLeido,
            aceptaLaCuenta: aceptaLaCuenta, verLaLista: verLaLista)
    }

    /// El grupo de líneas de la tarjeta de `cuenta`, la principal primero y sus líneas en el orden de `AccountLineLogic`.
    /// Una cuenta normal (o una tarjeta sin líneas) es ella sola. Abierta desde una línea, el grupo es el mismo.
    static func lineas(de cuenta: Account, context: ModelContext) -> [Account] {
        let todas: [Account]
        do {
            todas = try context.fetch(FetchDescriptor<Account>())
        } catch {
            #if DEBUG
            print("ConciliadorModelo: Error: leyendo las líneas de la tarjeta: \(error)")
            #endif
            return [cuenta]
        }
        let roles = todas.lineRoles
        let porID = Dictionary(todas.map { ($0.shortcutID, $0) }, uniquingKeysWith: { a, _ in a })
        var principal = cuenta
        if case .line(let principalID)? = roles[cuenta.shortcutID], let cabeza = porID[principalID] {
            principal = cabeza
        }
        guard case .principal(let lineIDs)? = roles[principal.shortcutID] else { return [principal] }
        return [principal] + lineIDs.compactMap { porID[$0] }
    }

    /// Las filas leídas, con su borrador (sin insertar) para el nombre y la categoría que sugiere Yala.
    private func filasDelBanco(context: ModelContext) -> [ConciliadorMotor.FilaBanco] {
        descartarBorradores()
        var filas: [ConciliadorMotor.FilaBanco] = []
        var siguiente = 0
        for respuesta in lector.respuestas {
            for movimiento in respuesta.transactions {
                guard let monto = movimiento.amount else { continue }
                let fecha = Self.fecha(movimiento.date, calendar: calendar)
                let nombre = Self.nombre(movimiento)
                let crudo = Self.crudo(movimiento, nombre: nombre)
                let id = siguiente
                siguiente += 1
                filas.append(ConciliadorMotor.FilaBanco(
                    id: id, fecha: fecha ?? .distantPast, monto: monto, nombre: nombre, crudo: crudo,
                    moneda: aceptaLaCuenta ? nil : movimiento.currency))
                let sola = VisionResponse(imageType: "list", transactions: [movimiento], confidence: respuesta.confidence)
                if let borrador = VisionDraftFactory.makeDrafts(from: sola, rawText: nil, context: context).first {
                    // Sin nombre leído se queda el que puso la fábrica («Transferencia», card YAL-732).
                    if !nombre.isEmpty { borrador.note = nombre }
                    borrador.evidence = crudo
                    borrador.sourceType = .bankStatement
                    borrador.account = nil
                    borradores[id] = borrador
                }
            }
        }
        return filas
    }

    /// Lo que una línea pone en el motor: sus registros del período (con sus compras en cuotas), el saldo con el que
    /// empezó el período y sus compras en cuotas de antes (sus cuotas llegan en este estado de cuenta). `prefijo` hace
    /// únicas las claves entre líneas.
    private func registrosDeYala(de linea: Account, prefijo: String,
                                 context: ModelContext) -> ConciliadorTarjeta.EntradaLinea {
        let id = linea.persistentModelID
        let todos: [TransactionItem]
        do {
            todos = try context.fetch(FetchDescriptor<TransactionItem>()).filter { $0.account?.persistentModelID == id }
        } catch {
            #if DEBUG
            print("ConciliadorModelo: Error: leyendo los registros de la cuenta: \(error)")
            #endif
            todos = []
        }
        let esTarjeta = CompraEnCuotasService.esTarjeta(linea)
        var delPeriodo: [ConciliadorMotor.RegistroYala] = []
        var anteriores: [ConciliadorMotor.RegistroYala] = []
        var inicial = 0.0
        for (indice, tx) in todos.enumerated() {
            let cuotas = esTarjeta ? CreditCardReminderScheduler.installmentTerms(of: tx) : nil
            let clave = "\(prefijo)y\(indice)"
            let registro = ConciliadorMotor.RegistroYala(
                id: clave, fecha: tx.date, monto: tx.amount, nombre: Self.nombre(de: tx),
                esAjuste: ConciliadorLogica.esAjuste(tipo: tx.balanceAdjustmentType), cuotas: cuotas)
            if tx.date < mes.start {
                inicial += tx.amount
                if cuotas != nil { anteriores.append(registro) }
            } else if mes.contains(tx.date) {
                registros[clave] = tx
                delPeriodo.append(registro)
            }
        }
        return ConciliadorTarjeta.EntradaLinea(
            linea: ConciliadorTarjeta.Linea(id: linea.shortcutID, moneda: linea.currencyCode),
            yala: delPeriodo, saldoInicial: inicial, cuotasAnteriores: anteriores)
    }

    // MARK: - Lo que se ve

    /// El saldo final de la principal según lo marcado.
    var saldoFinal: Double {
        guard let resultado else { return 0 }
        return saldoFinal(resultado)
    }

    /// El saldo final de una línea según lo marcado (los ids son únicos entre líneas: marcar en una no mueve otra).
    func saldoFinal(_ resultado: ConciliadorMotor.Resultado) -> Double {
        ConciliadorMotor.saldoFinal(resultado, faltasMarcadas: marcadas, montosCorregidos: corregidos,
                                    soloMovidos: Set(movidos.keys), cuotasMarcadas: cuotasMarcadas)
    }

    var saldoBanco: Double { resultado?.saldoBanco ?? 0 }

    var cuadraAhora: Bool { ConciliadorMotor.cuadra(saldoFinal, saldoBanco) }

    /// Los marcados sin categoría: no se pueden registrar hasta elegirla (sí pueden ir a la Bandeja).
    var marcadasSinCategoria: Int {
        marcadas.union(cuotasMarcadas).filter { borradores[$0]?.subcategory == nil }.count
    }

    func borrador(_ fila: ConciliadorMotor.FilaBanco) -> InboxDraft? { borradores[fila.id] }

    func registro(_ id: String) -> TransactionItem? { registros[id] }

    /// Las otras cuentas de la persona en la misma moneda: adónde se puede mover un «solo en Yala». Efectivo primero.
    func cuentasDestino(context: ModelContext) -> [Account] {
        let propia = cuenta.persistentModelID
        let todas: [Account]
        do {
            todas = try context.fetch(FetchDescriptor<Account>())
        } catch {
            #if DEBUG
            print("ConciliadorModelo: Error: leyendo las cuentas: \(error)")
            #endif
            return []
        }
        return todas
            .filter { $0.persistentModelID != propia && !$0.isArchived && !$0.isSystemAccount && $0.parentAccountID == nil }
            .filter { $0.currencyCode == cuenta.currencyCode }
            .sorted { a, b in
                let ea = AccountType(rawValue: a.type) == .cash, eb = AccountType(rawValue: b.type) == .cash
                if ea != eb { return ea }
                return a.name.localizedStandardCompare(b.name) == .orderedAscending
            }
    }

    /// Marca o desmarca todo lo que falta, en todas las líneas. Las cuotas ya registradas no entran: se marcan una a una.
    func alternarTodas() {
        guard !resultados.isEmpty else { return }
        marcadas = marcadas.isEmpty ? Set(resultados.flatMap { $0.resultado.faltan.map(\.id) }) : []
    }

    // MARK: - Guardar

    /// Guarda lo decidido y pasa a «Listo».
    func confirmar(_ destino: ConciliadorLogica.Destino, context: ModelContext, currencyConverter: CurrencyConverter) {
        guard let resultado else { return }
        let todos = resultados.map(\.resultado)
        let filasElegidas = todos.flatMap { r in
            r.faltan.filter { marcadas.contains($0.id) }
                + r.cuotasRegistradas.map(\.banco).filter { cuotasMarcadas.contains($0.id) }
        }
        var elegidos: [InboxDraft] = []
        for fila in filasElegidas {
            guard let borrador = borradores[fila.id] else { continue }
            if borrador.modelContext == nil { context.insert(borrador) }
            // Cada fila en su línea: la de su moneda en una tarjeta bimoneda.
            borrador.account = lineaDeLaFila[fila.id] ?? cuenta
            borrador.needsUserInput.removeAll { $0 == DraftInputRequirement.account }
            borrador.sourceType = .bankStatement
            elegidos.append(borrador)
        }

        var montosCambiados = 0
        for pareja in todos.flatMap(\.montoDistinto) where corregidos.contains(pareja.banco.id) {
            guard let tx = registros[pareja.yala.id] else { continue }
            tx.amount = pareja.banco.monto
            tx.recalculatePreferredCurrency(context: context)
            montosCambiados += 1
        }
        var movidosHechos = 0
        for (clave, destinoCuenta) in movidos {
            guard let tx = registros[clave] else { continue }
            tx.account = destinoCuenta
            movidosHechos += 1
        }
        for r in todos { aprenderNombres(r, context: context) }

        var registrados = 0
        do {
            try context.save()
            if destino == .registrar {
                DraftService.shared.setContext(context)
                for borrador in elegidos where borrador.isReadyToApprove {
                    do {
                        _ = try DraftService.shared.approveDraft(borrador, currencyConverter: currencyConverter)
                        registrados += 1
                    } catch {
                        #if DEBUG
                        print("ConciliadorModelo: Error: registrando un movimiento del banco: \(error)")
                        #endif
                    }
                }
            }
        } catch {
            #if DEBUG
            print("ConciliadorModelo: Error: guardando la conciliación: \(error)")
            #endif
        }
        descartarBorradores(conservar: Set(elegidos.map(ObjectIdentifier.init)))
        SessionState.shared.incrementDataVersion()

        let aBandeja = destino == .bandeja ? elegidos.count : elegidos.count - registrados
        let porLinea = zip(lineas, todos).map { linea, r in
            ResumenLinea(lineaID: linea.shortcutID, moneda: linea.currencyCode, saldoFinal: saldoFinal(r),
                         saldoBanco: r.saldoBanco)
        }
        resumen = Resumen(
            registrados: registrados, aBandeja: aBandeja, montosCambiados: montosCambiados, movidos: movidosHechos,
            saldoFinal: saldoFinal,
            saldoBanco: resultado.saldoBanco, destino: destino, fueRegalo: acceso == .regalo, lineas: porLinea)
        fase = .listo
    }

    /// «Ajustar X»: un ajuste de saldo en la principal por lo que queda, el último día del período (en una tarjeta con
    /// día de corte, el día de corte).
    func ajustar(context: ModelContext) {
        guard let principal = resumen?.lineas.first?.lineaID ?? lineas.first?.shortcutID else { return }
        ajustar(linea: principal, context: context)
    }

    /// El ajuste de UNA línea de la tarjeta (por su `shortcutID`), si no cuadra. Las demás no se tocan.
    func ajustar(linea lineaID: UUID, context: ModelContext) {
        guard var resumen, let indice = resumen.lineas.firstIndex(where: { $0.lineaID == lineaID }),
              resumen.lineas[indice].ofreceAjuste(destino: resumen.destino),
              let cuentaDeLaLinea = lineas.first(where: { $0.shortcutID == lineaID }),
              let subcategoria = InitialBalanceService.ensureBalanceAdjustmentSubcategoryExists(context: context)
        else { return }
        let linea = resumen.lineas[indice]
        _ = InitialBalanceService.createAdjustment(
            targetBalance: linea.saldoBanco, currentBalance: linea.saldoFinal, for: cuentaDeLaLinea,
            subcategory: subcategoria, date: ConciliadorTarjeta.fechaDelAjuste(mes, calendar: calendar),
            context: context)
        do {
            try context.save()
        } catch {
            #if DEBUG
            print("ConciliadorModelo: Error: guardando el ajuste: \(error)")
            #endif
        }
        SessionState.shared.incrementDataVersion()
        resumen.lineas[indice].ajustado = true
        if indice == 0 { resumen.ajustado = true }
        self.resumen = resumen
    }

    /// Lo no guardado se retira: un borrador que nadie eligió no llega a la Bandeja aunque SwiftData lo haya metido en el
    /// contexto al ponerle la categoría.
    func descartarBorradores(conservar: Set<ObjectIdentifier> = []) {
        for borrador in borradores.values where !conservar.contains(ObjectIdentifier(borrador)) {
            guard let contexto = borrador.modelContext, !borrador.isDeleted, borrador.status == .pending else { continue }
            contexto.delete(borrador)
        }
        borradores = [:]
    }

    private func aprenderNombres(_ resultado: ConciliadorMotor.Resultado, context: ModelContext) {
        let memoria = MerchantMemoryService(modelContext: context)
        for pareja in resultado.coinciden where pareja.otroNombre {
            guard let tx = registros[pareja.yala.id], let subcategoria = tx.subcategory else { continue }
            let crudo = pareja.banco.crudo.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !crudo.isEmpty else { continue }
            memoria.updateMemory(merchantRaw: crudo, subcategory: subcategoria, wasCorrection: false)
        }
    }

    // MARK: - Piezas

    static func fecha(_ texto: String?, calendar: Calendar) -> Date? {
        guard let texto else { return nil }
        let formato = DateFormatter()
        formato.calendar = calendar
        formato.timeZone = calendar.timeZone
        formato.locale = Locale(identifier: "en_US_POSIX")
        formato.dateFormat = "yyyy-MM-dd"
        return formato.date(from: texto)
    }

    /// El nombre que sugiere la lectura: el comercio limpio, o el detalle si no hay comercio.
    static func nombre(_ movimiento: VisionTransaction) -> String {
        for texto in [movimiento.merchant, movimiento.note] {
            guard let texto, !texto.trimmingCharacters(in: .whitespaces).isEmpty else { continue }
            let limpio = VisionNoteCleaner.clean(texto)
            return limpio.isEmpty ? texto : limpio
        }
        return ""
    }

    /// Lo que escribe el banco: el detalle leído si lo hay, o el comercio tal cual.
    static func crudo(_ movimiento: VisionTransaction, nombre: String) -> String {
        for texto in [movimiento.note, movimiento.merchant] {
            if let texto, !texto.trimmingCharacters(in: .whitespaces).isEmpty { return texto }
        }
        return nombre
    }

    static func nombre(de tx: TransactionItem) -> String {
        if let nota = tx.note?.trimmingCharacters(in: .whitespaces), !nota.isEmpty { return nota }
        return tx.subcategory?.name ?? ""
    }
}
